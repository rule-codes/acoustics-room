public import Acoustics
internal import Complex
internal import Fourier
public import ISO_9613_1
internal import Numeric
internal import Point
internal import Standard_Library_Extensions
public import Vector
internal import _Concurrency

extension Acoustics {
    @frozen public struct Room: Hashable, Sendable {
        public var size: Vector<3, Double>
        public var near: [Bands]
        public var far: [Bands]
        public var air: ISO.`9613`.`1`.Atmosphere
        public var noise: Bands?

        public init(size: Vector<3, Double>, near: [Bands], far: [Bands], air: ISO.`9613`.`1`.Atmosphere, noise: Bands? = nil) {
            precondition(near.count == 3 && far.count == 3, "Three surfaces through the origin and three opposite")
            self.size = size
            self.near = near
            self.far = far
            self.air = air
            self.noise = noise
        }
    }
}

extension Acoustics.Room {
    public init(size: Vector<3, Double>, walls: Bands, floor: Bands, ceiling: Bands, air: ISO.`9613`.`1`.Atmosphere, noise: Bands? = nil) {
        self.init(size: size, near: [walls, walls, floor], far: [walls, walls, ceiling], air: air, noise: noise)
    }

    public var speed: Double {
        Acoustics.Air.room.speed.underlying * (air.temperature / ISO.`9613`.`1`.Atmosphere.reference.temperature).squareRoot()
    }

    public var volume: Double { size[0] * size[1] * size[2] }

    public var area: Double { 2 * (size[0] * size[1] + size[0] * size[2] + size[1] * size[2]) }

    public var absorbing: Bands {
        Bands(Bands.frequencies.indices.map(absorbing(in:)))
    }

    func absorbing(in band: Int) -> Double {
        var sum = 0.0
        for axis in 0..<3 {
            let face = size.components[(axis + 1) % 3] * size.components[(axis + 2) % 3]
            sum += face * (near[axis].values[band] + far[axis].values[band])
        }
        return sum / area
    }

    func airborne(in band: Int) -> Double {
        air.attenuation(at: Bands.frequencies[band]) * Bands.nepers
    }

    public var sabine: Bands {
        Bands(
            Bands.frequencies.indices.map { band in
                24 * Bands.tenfold * volume / (speed * (area * absorbing(in: band) + 4 * airborne(in: band) * volume))
            }
        )
    }

    public var eyring: Bands {
        Bands(
            Bands.frequencies.indices.map { band in
                let loss = Swift.min(Swift.max(absorbing(in: band), 1e-6), 1 - 1e-9)
                return 24 * Bands.tenfold * volume / (speed * (-area * Bands.logarithm(1 - loss) + 4 * airborne(in: band) * volume))
            }
        )
    }
}

extension Acoustics.Room {
    public func arrivals(from source: Source, to microphone: Microphone, within: Double) -> [Arrival] {
        var arrivals: [Arrival] = []
        images(from: source, to: microphone, within: within) { distance, reflections, direction, arriving, gains in
            arrivals.append(Arrival(delay: distance / speed, distance: distance, reflections: reflections, direction: direction, from: arriving, gains: Bands(gains.indices.map { gains[$0] })))
        }
        return arrivals
    }

    func images(
        from source: Source,
        to microphone: Microphone,
        within: Double,
        _ image: (_ distance: Double, _ reflections: Int, _ direction: Int, _ arriving: Vector<3, Double>, _ gains: [7 of Double]) -> Void
    ) {
        let reach = speed * within
        let fading = [7 of Double] { air.attenuation(at: Bands.frequencies[$0]) }
        let most = [3 of Int] { Int(reach / size.components[$0]) + 1 }
        for x in (-most[0]...most[0]) {
            for y in (-most[1]...most[1]) {
                for z in (-most[2]...most[2]) {
                    let order: [3 of Int] = [x, y, z]
                    var mirrored: [3 of Double] = [0, 0, 0]
                    var reflections = 0
                    for axis in order.indices {
                        let count = order[axis]
                        mirrored[axis] =
                            count % 2 == 0
                            ? Double(count) * size.components[axis] + source.position.coordinates.components[axis]
                            : Double(count + 1) * size.components[axis] - source.position.coordinates.components[axis]
                        reflections += Int(count.magnitude)
                    }
                    let across: [3 of Double] = [microphone.position[0] - mirrored[0], microphone.position[1] - mirrored[1], microphone.position[2] - mirrored[2]]
                    let exact = (across[0] * across[0] + across[1] * across[1] + across[2] * across[2]).squareRoot()
                    guard exact <= reach else { continue }
                    var gains = [7 of Double](repeating: 1)
                    for axis in order.indices {
                        let count = order[axis]
                        let bounces = Int(count.magnitude)
                        let low = count < 0 ? (bounces + 1) / 2 : bounces / 2
                        let high = count > 0 ? (bounces + 1) / 2 : bounces / 2
                        for band in gains.indices {
                            gains[band] *= Double.math.pow(1 - near[axis].values[band], Double(low) / 2) * Double.math.pow(1 - far[axis].values[band], Double(high) / 2)
                        }
                    }
                    let distance = Swift.max(exact, 0.05)
                    let arriving = Vector<3, Double>(x: -across[0] / distance, y: -across[1] / distance, z: -across[2] / distance)
                    let leaving = Vector<3, Double>(
                        x: across[0] / distance * (x % 2 == 0 ? 1 : -1),
                        y: across[1] / distance * (y % 2 == 0 ? 1 : -1),
                        z: across[2] / distance * (z % 2 == 0 ? 1 : -1)
                    )
                    let chosen = source.nearest(to: leaving)
                    let directed = source.directivity.gains[chosen.direction]
                    let common = chosen.gain * microphone.gain(from: arriving) / distance
                    for band in gains.indices {
                        gains[band] *= common * directed.values[band] * Double.math.pow(10, -fading[band] * distance / 20)
                    }
                    image(exact, reflections, chosen.direction, arriving, gains)
                }
            }
        }
    }
}

extension Acoustics.Room {
    static let taps = 255
    static let lines = 512
    static let wide = 1_023
    static let fine = 2_048
    static let density = 2_000.0

    public func responses(
        from source: Source,
        to microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) -> [[[Double]]] {
        let ring = eyring
        let longest = ring.values.reduce(0, Swift.max)
        let half = (Self.wide - 1) / 2
        let lead = (Self.taps - 1) / 2
        let length = Int((mixing + longest * 7 / 6) / interval) + Self.wide
        let directions = source.directivity.directions.count
        var responses = [[[Double]]](
            repeating: [[Double]](repeating: [Double](repeating: 0, count: length), count: directions),
            count: microphones.count
        )
        var heights = [Double](repeating: 0, count: Self.fine / 2 + 1)
        var early = [Double](repeating: 0, count: Self.taps)
        for (index, microphone) in microphones.enumerated() {
            images(from: source, to: microphone, within: mixing) { distance, _, direction, _, gains in
                let delay = distance / speed / interval
                let whole = Int(delay)
                Bands.fill(&early, heights: &heights, lines: Self.lines, late: delay - Double(whole), every: interval) { frequency in
                    var sum = 0.0
                    for band in gains.indices { sum += gains[band] * Bands.share(of: band, at: frequency) }
                    return sum
                }
                Self.add(early, scaled: 1, into: &responses[index][direction], late: whole - lead)
            }
        }
        guard !microphones.isEmpty else { return responses }
        let factors = Self.factors(microphones, lines: Self.fine, every: interval, speed: speed)
        let shares = source.shares
        let each = Self.density / Double(directions)
        let level = (4 * Double.pi * speed / (volume * Self.density)).squareRoot()
        var kernels = microphones.indices.map { listener in [[Double]](repeating: [Double](repeating: 0, count: Self.wide), count: listener + 1) }
        var pulses: [(place: Int, sign: Double)] = []
        for band in Bands.frequencies.indices {
            let seconds = ring.values[band]
            for listener in microphones.indices {
                for draw in 0...listener {
                    Bands.fill(&kernels[listener][draw], heights: &heights, lines: Self.fine, late: 0, every: interval) { frequency in
                        let line = Int((frequency * Double(Self.fine) * interval).rounded())
                        return Bands.share(of: band, at: frequency).squareRoot() * factors[(line * microphones.count + listener) * microphones.count + draw]
                    }
                    for tap in kernels[listener][draw].indices { kernels[listener][draw][tap] *= microphones[listener].everywhere }
                }
            }
            for direction in source.directivity.directions.indices {
                let gain = source.directivity.gains[direction].values[band] * (Double(directions) * shares[direction]).squareRoot()
                for draw in microphones.indices {
                    Self.velvet(into: &pulses, from: mixing, ringing: seconds, each: each, every: interval, using: &generator)
                    guard gain != 0 else { continue }
                    for (place, sign) in pulses {
                        let size = sign * gain * level * Double.math.exp(-6.908 * Double(place) * interval / seconds)
                        for listener in draw..<microphones.count {
                            Self.add(kernels[listener][draw], scaled: size, into: &responses[listener][direction], late: place - half)
                        }
                    }
                }
            }
        }
        return responses
    }

    public func heard(
        _ sounds: [Sounding],
        by microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) async -> [[Double]] {
        let all = sounds.map { responses(from: $0.source, to: microphones, every: interval, mixing: mixing, using: &generator) }
        var total = 0
        for (sound, responses) in zip(sounds, all) {
            let longest = sound.signals.reduce(0) { Swift.max($0, $1.count) }
            let reach = responses.joined().reduce(0) { Swift.max($0, $1.count) }
            if longest > 0 && reach > 0 { total = Swift.max(total, longest + reach - 1) }
        }
        var heard = [[Double]](repeating: [Double](repeating: 0, count: total), count: microphones.count)
        guard total > 0 else { return heard }
        var power = 1
        while power < total { power *= 2 }
        let size = power
        let length = total
        let transform: Fourier.Transform<Double>
        do {
            transform = try Fourier.Transform<Double>(count: Cardinal(UInt(size)))
        } catch {
            preconditionFailure("A transform of \(size) samples")
        }
        @Sendable func spectrum(_ samples: [Double]) -> [Complex.Number<Double>] {
            do {
                return try transform.forward(real: samples + [Double](repeating: 0, count: size - samples.count))
            } catch {
                preconditionFailure("A transform of \(size) samples")
            }
        }
        let signals = sounds.flatMap { sound in sound.signals.map { $0 } }
        let made = await withTaskGroup(of: (Int, [Complex.Number<Double>]).self) { group in
            for (index, samples) in signals.enumerated() where !samples.isEmpty {
                group.addTask { (index, spectrum(samples)) }
            }
            var made: [Int: [Complex.Number<Double>]] = [:]
            for await (index, spectrum) in group { made[index] = spectrum }
            return made
        }
        let first = sounds.indices.map { place in sounds[..<place].reduce(0) { $0 + $1.signals.count } }
        let done = await withTaskGroup(of: (Int, [Double]).self) { group in
            for index in microphones.indices {
                group.addTask { [all] in
                    var sum: [Complex.Number<Double>] = []
                    for (place, sound) in sounds.enumerated() {
                        let each = all[place][index]
                        var paths: [(Int, [Double])] = []
                        if sound.signals.count == 1 {
                            var summed = [Double](repeating: 0, count: each[0].count)
                            for response in each { for place in response.indices { summed[place] += response[place] } }
                            paths = [(first[place], summed)]
                        } else {
                            paths = Swift.Array(zip(sound.signals.indices.map { first[place] + $0 }, each))
                        }
                        for (signal, response) in paths where !response.isEmpty {
                            guard let heard = made[signal] else { continue }
                            let answer = spectrum(response)
                            if sum.isEmpty {
                                sum = zip(heard, answer).map { $0 * $1 }
                            } else {
                                for bin in heard.indices { sum[bin] += heard[bin] * answer[bin] }
                            }
                        }
                    }
                    guard !sum.isEmpty else { return (index, []) }
                    do {
                        let back = try transform.inverse(real: sum)
                        return (index, Swift.Array(back.prefix(length)))
                    } catch {
                        preconditionFailure("A transform of \(size) samples")
                    }
                }
            }
            var done: [Int: [Double]] = [:]
            for await (index, back) in group { done[index] = back }
            return done
        }
        for (index, back) in done {
            for place in back.indices { heard[index][place] += back[place] }
        }
        if let noise {
            let floor = Self.noise(noise, for: microphones, count: total, every: interval, speed: speed, using: &generator)
            for index in heard.indices { for place in heard[index].indices { heard[index][place] += floor[index][place] } }
        }
        return heard
    }

    public func heard(
        _ signals: [[Double]],
        from source: Source,
        by microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) async -> [[Double]] {
        await heard([Sounding(source, signals)], by: microphones, every: interval, mixing: mixing, using: &generator)
    }
}

extension Acoustics.Room {
    static func factors(_ microphones: [Microphone], lines: Int, every interval: Double, speed: Double) -> [Double] {
        let count = microphones.count
        var factors = [Double](repeating: 0, count: (lines / 2 + 1) * count * count)
        var matrix = [Double](repeating: 0, count: count * count)
        for line in 0...lines / 2 {
            let frequency = Double(line) / (Double(lines) * interval)
            for row in 0..<count {
                matrix[row * count + row] = 1
                for column in 0..<row {
                    let alike = Swift.min(Swift.max(Microphone.coherence(microphones[row], microphones[column], at: frequency, speed: speed), -1), 1)
                    matrix[row * count + column] = alike
                    matrix[column * count + row] = alike
                }
            }
            let base = line * count * count
            for row in 0..<count {
                for column in 0...row {
                    var sum = matrix[row * count + column]
                    for inner in 0..<column { sum -= factors[base + row * count + inner] * factors[base + column * count + inner] }
                    if row == column {
                        factors[base + row * count + row] = Swift.max(sum, 0).squareRoot()
                    } else {
                        let pivot = factors[base + column * count + column]
                        factors[base + row * count + column] = pivot > 1e-9 ? sum / pivot : 0
                    }
                }
            }
        }
        return factors
    }

    static func noise(_ levels: Bands, for microphones: [Microphone], count: Int, every interval: Double, speed: Double, using generator: inout some RandomNumberGenerator) -> [[Double]] {
        let densities = Bands(
            Bands.frequencies.indices.map { band in
                let square = 4e-10 * Double.math.pow(10, levels.values[band] / 10)
                return 10 * Double.math.log10(square / (Bands.frequencies[band] / 2.0.squareRoot()))
            }
        )
        let factors = factors(microphones, lines: fine, every: interval, speed: speed)
        let half = (wide - 1) / 2
        var draws: [[Double]] = []
        for _ in microphones.indices {
            var draw = [Double](repeating: 0, count: count + wide)
            for place in draw.indices { draw[place] = gaussian(using: &generator) }
            draws.append(draw)
        }
        return microphones.indices.map { listener in
            let paths: [([Double], [Double])] = (0...listener).map { index in
                let kernel = Bands.kernel(taps: wide, lines: fine, late: 0, every: interval) { frequency in
                    guard frequency > 0 else { return 0 }
                    let line = Int((frequency * Double(fine) * interval).rounded())
                    let density = Double.math.pow(10, densities.value(at: frequency) / 10)
                    return (density / (2 * interval)).squareRoot() * factors[(line * microphones.count + listener) * microphones.count + index]
                }
                return (draws[index], kernel.map { $0 * microphones[listener].everywhere })
            }
            let heard = convolve(paths, count: count + 2 * half)
            return Array(heard[(2 * half)..<(2 * half + count)])
        }
    }

    static func gaussian(using generator: inout some RandomNumberGenerator) -> Double {
        let first: Double = generator.unit()
        let second: Double = generator.unit()
        return (-2 * Double.math.log(1 - first)).squareRoot() * Double.math.cos(2 * Double.pi * second)
    }

    static func convolve(_ paths: [([Double], [Double])], count: Int) -> [Double] {
        let needed = paths.reduce(0) { Swift.max($0, $1.0.count + $1.1.count - 1) }
        guard needed > 0, count > 0 else { return [Double](repeating: 0, count: count) }
        var size = 1
        while size < needed { size *= 2 }
        do {
            let transform = try Fourier.Transform<Double>(count: Cardinal(UInt(size)))
            var sum: [Complex.Number<Double>] = []
            for (signal, response) in paths where !signal.isEmpty && !response.isEmpty {
                let first = try transform.forward(real: signal + [Double](repeating: 0, count: size - signal.count))
                let second = try transform.forward(real: response + [Double](repeating: 0, count: size - response.count))
                if sum.isEmpty {
                    sum = zip(first, second).map { $0 * $1 }
                } else {
                    for bin in first.indices { sum[bin] += first[bin] * second[bin] }
                }
            }
            guard !sum.isEmpty else { return [Double](repeating: 0, count: count) }
            let back = try transform.inverse(real: sum)
            return (0..<count).map { $0 < back.count ? back[$0] : 0 }
        } catch {
            preconditionFailure("A transform of \(size) samples")
        }
    }

    static func velvet(
        into pulses: inout [(place: Int, sign: Double)],
        from start: Double,
        ringing: Double,
        each: Double,
        every interval: Double,
        using generator: inout some RandomNumberGenerator
    ) {
        let cell = 1 / (each * interval)
        let first = start / interval
        let cells = Int(ringing * 70 / 60 / interval / cell)
        pulses.removeAll(keepingCapacity: true)
        pulses.reserveCapacity(Swift.max(cells, 0))
        var index = 0
        while index < cells {
            let offset: Double = generator.unit()
            let coin: Double = generator.unit()
            pulses.append((Int(first + (Double(index) + offset) * cell), coin < 0.5 ? -1 : 1))
            index += 1
        }
    }

    static func add(_ signal: [Double], scaled weight: Double, into sum: inout [Double], late: Int) {
        let from = Swift.max(0, -late)
        let to = Swift.min(signal.count, sum.count - late)
        guard from < to else { return }
        var index = from
        while index < to {
            sum[index + late] += weight * signal[index]
            index += 1
        }
    }
}

extension Acoustics.Room {
    public static var chamber: Self {
        Self(
            size: Vector(x: 11, y: 8, z: 5),
            walls: Material.Wooden.lining,
            floor: Material.Floor.stage,
            ceiling: Material.woodOnStuds,
            air: ISO.`9613`.`1`.Atmosphere(temperature: 293.15, humidity: 50)
        )
    }

    public static var parlour: Self {
        Self(
            size: Vector(x: 5, y: 4, z: 2.7),
            walls: Material.plasterboard,
            floor: Material.carpet,
            ceiling: Material.plasterboard,
            air: ISO.`9613`.`1`.Atmosphere(temperature: 293.15, humidity: 50)
        )
    }
}
