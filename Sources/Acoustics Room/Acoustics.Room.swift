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
        public var near: Vector<3, Bands>
        public var far: Vector<3, Bands>
        public var air: ISO.`9613`.`1`.Atmosphere
        public var noise: Bands?

        public init(size: Vector<3, Double>, near: Vector<3, Bands>, far: Vector<3, Bands>, air: ISO.`9613`.`1`.Atmosphere, noise: Bands? = nil) {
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
        self.init(size: size, near: Vector(x: walls, y: walls, z: floor), far: Vector(x: walls, y: walls, z: ceiling), air: air, noise: noise)
    }

    public var speed: Double {
        Acoustics.Air.room.speed.underlying * (air.temperature / ISO.`9613`.`1`.Atmosphere.reference.temperature).squareRoot()
    }

    public var volume: Double { size[0] * size[1] * size[2] }

    public var area: Double { 2 * (size[0] * size[1] + size[0] * size[2] + size[1] * size[2]) }

    public var absorbing: Bands {
        let area = area
        let faces = Vector<3, Double>(x: size[1] * size[2], y: size[2] * size[0], z: size[0] * size[1])
        var sums = [7 of Double](repeating: 0)
        for band in 0..<7 {
            sums[band] += faces[0] * (near[0].values[band] + far[0].values[band])
            sums[band] += faces[1] * (near[1].values[band] + far[1].values[band])
            sums[band] += faces[2] * (near[2].values[band] + far[2].values[band])
            sums[band] /= area
        }
        return Bands(sums)
    }

    var airborne: Bands {
        var losses = Bands.frequencies
        for band in losses.indices { losses[band] = air.attenuation(at: losses[band]) * Bands.nepers }
        return Bands(losses)
    }

    public var sabine: Bands { ringing { $0 } }

    public var eyring: Bands {
        ringing { absorbing in -Bands.logarithm(1 - Swift.min(Swift.max(absorbing, 1e-6), 1 - 1e-9)) }
    }

    private func ringing(_ loss: (_ absorbing: Double) -> Double) -> Bands {
        var seconds = absorbing.values
        let airborne = airborne.values
        for band in 0..<7 {
            seconds[band] = 24 * Bands.tenfold * volume / (speed * (area * loss(seconds[band]) + 4 * airborne[band] * volume))
        }
        return Bands(seconds)
    }
}

extension Acoustics.Room {
    public func arrivals(from source: Source, to microphone: Microphone, within: Double) throws(Error) -> [Arrival] {
        var arrivals: [Arrival] = []
        try images(from: source, to: microphone, within: within) { image throws(Error) in arrivals.append(image) }
        return arrivals
    }

    func images(from source: Source, to microphone: Microphone, within: Double, _ image: (Arrival) throws(Error) -> Void) throws(Error) {
        let speed = speed
        let reach = speed * within
        var fading = Bands.frequencies
        for band in fading.indices { fading[band] = air.attenuation(at: fading[band]) }
        let rooms = (x: try Self.rooms(within: reach, across: size[0]), y: try Self.rooms(within: reach, across: size[1]), z: try Self.rooms(within: reach, across: size[2]))
        for x in rooms.x {
            for y in rooms.y {
                for z in rooms.z {
                    let across = Vector<3, Double>(
                        x: microphone.position[0] - Self.mirrored(source.position[0], x, across: size[0]),
                        y: microphone.position[1] - Self.mirrored(source.position[1], y, across: size[1]),
                        z: microphone.position[2] - Self.mirrored(source.position[2], z, across: size[2])
                    )
                    let exact = (across[0] * across[0] + across[1] * across[1] + across[2] * across[2]).squareRoot()
                    guard exact <= reach else { continue }
                    let distance = Swift.max(exact, 0.05)
                    let arriving = Vector<3, Double>(x: -across[0] / distance, y: -across[1] / distance, z: -across[2] / distance)
                    let leaving = Vector<3, Double>(
                        x: across[0] / distance * (x % 2 == 0 ? 1 : -1),
                        y: across[1] / distance * (y % 2 == 0 ? 1 : -1),
                        z: across[2] / distance * (z % 2 == 0 ? 1 : -1)
                    )
                    guard let chosen = source.leaving(leaving) else { return }
                    var gains = [7 of Double](repeating: 1)
                    Self.reflect(&gains, x, near: near[0], far: far[0])
                    Self.reflect(&gains, y, near: near[1], far: far[1])
                    Self.reflect(&gains, z, near: near[2], far: far[2])
                    let common = chosen.gain * microphone.gain(from: arriving) / distance
                    for band in 0..<7 {
                        gains[band] *= common * chosen.bands.values[band] * Double.math.pow(10, -fading[band] * distance / 20)
                    }
                    try image(
                        Arrival(
                            delay: exact / speed,
                            distance: exact,
                            reflections: Int(truncatingIfNeeded: x.magnitude &+ y.magnitude &+ z.magnitude),
                            direction: chosen.direction,
                            from: arriving,
                            gains: Bands(gains)
                        )
                    )
                }
            }
        }
    }

    static func rooms(within reach: Double, across size: Double) throws(Error) -> ClosedRange<Int> {
        guard let whole = UInt32(exactly: (reach / size).rounded(.towardZero)) else { throw .reach }
        let most = Int(whole) + 1
        return -most...most
    }

    static func mirrored(_ place: Double, _ room: Int, across size: Double) -> Double {
        room % 2 == 0 ? Double(room) * size + place : (Double(room) + 1) * size - place
    }

    static func reflect(_ gains: inout [7 of Double], _ room: Int, near: Bands, far: Bands) {
        let low = (Double(room) / 2).rounded(.down).magnitude
        let high = (Double(room) / 2).rounded(.up).magnitude
        for band in 0..<7 {
            gains[band] *= Double.math.pow(1 - near.values[band], low / 2) * Double.math.pow(1 - far.values[band], high / 2)
        }
    }

    static func samples(_ count: Double) throws(Error) -> Int {
        guard let whole = UInt32(exactly: count.rounded(.towardZero)) else { throw .length }
        return Int(whole)
    }
}

extension Acoustics.Room {
    static var taps: Int { 255 }
    static var lead: Int { 127 }
    static var wide: Int { 1_023 }
    static var half: Int { 511 }
    static let density = 2_000.0

    public func responses(
        from source: Source,
        to microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) throws(Error) -> [[[Double]]] {
        let ring = eyring.values
        var longest = 0.0
        for band in ring.indices { longest = Swift.max(longest, ring[band]) }
        let length = try Self.samples((mixing + longest * 7 / 6) / interval) + Self.wide
        let ways = source.directivity.ways
        var responses = [[[Double]]](
            repeating: [[Double]](repeating: [Double](repeating: 0, count: length), count: ways.count),
            count: microphones.count
        )
        guard !ways.isEmpty, !microphones.isEmpty else { return responses }
        var coarse = Spectrum.coarse
        var early = [Double](repeating: 0, count: Self.taps)
        for (listener, microphone) in microphones.enumerated() {
            try images(from: source, to: microphone, within: mixing) { image throws(Error) in
                let delay = image.delay / interval
                let whole = try Self.samples(delay)
                coarse.shape(every: interval) { image.gains.value(at: $0) }
                coarse.fill(&early, scaled: 1, late: delay - Double(whole))
                Self.lay(early, scaled: 1, late: whole - Self.lead, into: &responses, at: listener, from: image.direction)
            }
        }
        var paths: [Path] = []
        for (listener, (microphone, row)) in zip(microphones, Self.factors(microphones, every: interval, speed: speed)).enumerated() {
            for (draw, factor) in row.enumerated() {
                paths.append(Path(draw: draw, listener: listener, factor: factor, everywhere: microphone.everywhere, kernel: [Double](repeating: 0, count: Self.wide)))
            }
        }
        let shares = source.shares
        let each = Self.density / Double(ways.count)
        let level = (4 * Double.pi * speed / (volume * Self.density)).squareRoot()
        var fine = Spectrum.fine
        var pulses: [(place: Int, sign: Double)] = []
        for band in 0..<7 {
            let seconds = ring[band]
            for path in paths.indices {
                fine.shape(every: interval) { Bands.share(of: band, at: $0).squareRoot() }
                fine.scale(by: paths[path].factor)
                let everywhere = paths[path].everywhere
                fine.fill(&paths[path].kernel, scaled: everywhere, late: 0)
            }
            for (direction, (way, share)) in zip(ways, shares).enumerated() {
                let gain = way.gains.values[band] * (Double(ways.count) * share).squareRoot()
                for draw in microphones.indices {
                    try Self.velvet(into: &pulses, from: mixing, ringing: seconds, each: each, every: interval, using: &generator)
                    guard gain != 0 else { continue }
                    for (place, sign) in pulses {
                        let size = sign * gain * level * Double.math.exp(-6.908 * Double(place) * interval / seconds)
                        for path in paths where path.draw == draw {
                            Self.lay(path.kernel, scaled: size, late: place &- Self.half, into: &responses, at: path.listener, from: direction)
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
    ) async throws(Error) -> [[Double]] {
        var all: [(signals: [[Double]], responses: [[[Double]]])] = []
        all.reserveCapacity(sounds.count)
        for sound in sounds {
            all.append((sound.signals, try responses(from: sound.source, to: microphones, every: interval, mixing: mixing, using: &generator)))
        }
        do throws(Fourier.Error) {
            var heard = try await Self.convolved(all, for: microphones)
            guard let noise, let count = heard.first?.count, count > 0 else { return heard }
            let floors = try Self.noise(noise, for: microphones, count: count, every: interval, speed: speed, using: &generator)
            heard.merge(floors) { ear, floor in ear.merge(floor) { $0 += $1 } }
            return heard
        } catch {
            throw .length
        }
    }

    public func heard(
        _ signals: [[Double]],
        from source: Source,
        by microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) async throws(Error) -> [[Double]] {
        try await heard([Sounding(source, signals)], by: microphones, every: interval, mixing: mixing, using: &generator)
    }

    static func convolved(_ sounds: [(signals: [[Double]], responses: [[[Double]]])], for microphones: [Microphone]) async throws(Fourier.Error) -> [[Double]] {
        var total = 0
        for sound in sounds {
            let longest = sound.signals.reduce(0) { Swift.max($0, $1.count) }
            let reach = sound.responses.joined().reduce(0) { Swift.max($0, $1.count) }
            if longest > 0 && reach > 0 { total = Swift.max(total, longest &+ reach &- 1) }
        }
        let length = Swift.max(total, 0)
        let silence = [Double](repeating: 0, count: length)
        guard length > 0 else { return microphones.map { _ in silence } }
        let convolution = try Convolution(holding: length)
        let spectra = await withTaskGroup(of: (Signal, Result<[Complex.Number<Double>], Fourier.Error>).self) { group in
            for (place, sound) in sounds.enumerated() {
                for (index, samples) in sound.signals.enumerated() where !samples.isEmpty {
                    group.addTask { (Signal(sound: place, index: index), Result { () throws(Fourier.Error) in try convolution.spectrum(samples) }) }
                }
            }
            var spectra: [Signal: Result<[Complex.Number<Double>], Fourier.Error>] = [:]
            for await (signal, spectrum) in group { spectra[signal] = spectrum }
            return spectra
        }
        let ears = await withTaskGroup(of: (Int, Result<[Double], Fourier.Error>).self) { group in
            for ear in microphones.indices {
                group.addTask {
                    (ear, Result { () throws(Fourier.Error) in try Self.sum(sounds, spectra, at: ear, by: convolution, count: length) })
                }
            }
            var ears: [Int: Result<[Double], Fourier.Error>] = [:]
            for await (ear, heard) in group { ears[ear] = heard }
            return ears
        }
        var heard: [[Double]] = []
        heard.reserveCapacity(microphones.count)
        for ear in microphones.indices {
            guard let one = ears[ear] else { continue }
            heard.append(try one.get())
        }
        return heard
    }

    private static func sum(
        _ sounds: [(signals: [[Double]], responses: [[[Double]]])],
        _ spectra: [Signal: Result<[Complex.Number<Double>], Fourier.Error>],
        at ear: Int,
        by convolution: Convolution,
        count: Int
    ) throws(Fourier.Error) -> [Double] {
        var sum: [Complex.Number<Double>] = []
        for (place, sound) in sounds.enumerated() {
            let each = sound.responses[ear]
            for (index, response) in (sound.signals.count == 1 ? [mixed(each)] : each).enumerated() {
                guard let heard = spectra[Signal(sound: place, index: index)] else { continue }
                Convolution.add(try heard.get(), through: try convolution.spectrum(response), into: &sum)
            }
        }
        return Swift.Array(try convolution.signal(sum).prefix(count))
    }

    static func mixed(_ responses: [[Double]]) -> [Double] {
        responses.dropFirst().reduce(into: responses.first ?? []) { sum, response in
            sum.merge(response) { $0 += $1 }
        }
    }
}

extension Acoustics.Room {
    static func factors(_ microphones: [Microphone], every interval: Double, speed: Double) -> [[Spectrum]] {
        var rows: [[Spectrum]] = []
        rows.reserveCapacity(microphones.count)
        for microphone in microphones {
            var row: [Spectrum] = []
            var rest = Spectrum.fine
            rest.shape(every: interval) { _ in 1 }
            for (other, factors) in zip(microphones, rows) {
                var alike = Spectrum.fine
                alike.shape(every: interval) { frequency in
                    Swift.min(Swift.max(Microphone.coherence(microphone, other, at: frequency, speed: speed), -1), 1)
                }
                for (own, factor) in zip(row, factors) { alike.subtract(own, times: factor) }
                if let pivot = factors.last { alike.divide(by: pivot) }
                rest.subtract(alike, times: alike)
                row.append(alike)
            }
            rest.root()
            row.append(rest)
            rows.append(row)
        }
        return rows
    }

    static func noise(
        _ levels: Bands,
        for microphones: [Microphone],
        count: Int,
        every interval: Double,
        speed: Double,
        using generator: inout some RandomNumberGenerator
    ) throws(Fourier.Error) -> [[Double]] {
        var densities = Bands.frequencies
        for band in 0..<7 {
            let square = 4e-10 * Double.math.pow(10, levels.values[band] / 10)
            densities[band] = 10 * Double.math.log10(square / (densities[band] / 2.0.squareRoot()))
        }
        let density = Bands(densities)
        let convolution = try Convolution(holding: count &+ 2 &* wide)
        var draws: [[Complex.Number<Double>]] = []
        draws.reserveCapacity(microphones.count)
        for _ in microphones.indices {
            var draw = [Double](repeating: 0, count: Swift.max(count &+ wide, 0))
            for place in draw.indices { draw[place] = gaussian(using: &generator) }
            draws.append(try convolution.spectrum(draw))
        }
        var floors: [[Double]] = []
        floors.reserveCapacity(microphones.count)
        for (microphone, row) in zip(microphones, factors(microphones, every: interval, speed: speed)) {
            var sum: [Complex.Number<Double>] = []
            for (draw, factor) in zip(draws, row) {
                var heights = Spectrum.fine
                heights.shape(every: interval) { frequency in
                    guard frequency > 0 else { return 0 }
                    return (Double.math.pow(10, density.value(at: frequency) / 10) / (2 * interval)).squareRoot()
                }
                heights.scale(by: factor)
                var kernel = [Double](repeating: 0, count: wide)
                heights.fill(&kernel, scaled: microphone.everywhere, late: 0)
                Convolution.add(draw, through: try convolution.spectrum(kernel), into: &sum)
            }
            floors.append(Array(try convolution.signal(sum).dropFirst(wide - 1).prefix(count)))
        }
        return floors
    }

    static func gaussian(using generator: inout some RandomNumberGenerator) -> Double {
        let first: Double = generator.unit()
        let second: Double = generator.unit()
        return (-2 * Double.math.log(1 - first)).squareRoot() * Double.math.cos(2 * Double.pi * second)
    }

    static func velvet(
        into pulses: inout [(place: Int, sign: Double)],
        from start: Double,
        ringing: Double,
        each: Double,
        every interval: Double,
        using generator: inout some RandomNumberGenerator
    ) throws(Error) {
        let cell = 1 / (each * interval)
        let first = start / interval
        let cells = try samples(ringing * 70 / 60 / interval / cell)
        pulses.removeAll(keepingCapacity: true)
        pulses.reserveCapacity(cells)
        for index in 0..<cells {
            let offset: Double = generator.unit()
            let coin: Double = generator.unit()
            pulses.append((try samples(first + (Double(index) + offset) * cell), coin < 0.5 ? -1 : 1))
        }
    }

    static func lay(_ signal: [Double], scaled weight: Double, late: Int, into responses: inout [[[Double]]], at listener: Int, from direction: Int) {
        add(signal, scaled: weight, into: &responses[listener][direction], late: late)
    }

    static func add(_ signal: [Double], scaled weight: Double, into sum: inout [Double], late: Int) {
        let from = Swift.max(0, 0 &- late)
        let to = Swift.min(signal.count, sum.count &- late)
        for index in stride(from: from, to: to, by: 1) { sum[index &+ late] += weight * signal[index] }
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
