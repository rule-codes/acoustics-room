public import Acoustics
internal import Complex
internal import Dispatch
internal import Fourier
public import ISO_9613_1
internal import Lock
internal import Numeric
internal import Point
internal import Random
public import Vector

extension Acoustics {
    /// A box from the origin to `size`, in metres. `near` holds the absorption of the three surfaces through the
    /// origin (x, y, z: two walls and the floor), `far` of the three opposite. `noise` is the sound the room holds
    /// with no one playing, as octave-band levels in decibels re 20 µPa, or none.
    public struct Room: Hashable, Sendable {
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

    /// The speed of sound: that of `Acoustics.Air.room` at the standard's reference temperature, times
    /// √(temperature / reference) as for an ideal gas.
    public var speed: Double {
        Acoustics.Air.room.speed.underlying * (air.temperature / ISO.`9613`.`1`.Atmosphere.reference.temperature).squareRoot()
    }

    public var volume: Double { size[0] * size[1] * size[2] }

    public var area: Double { 2 * (size[0] * size[1] + size[0] * size[2] + size[1] * size[2]) }

    /// The mean absorption of the surfaces, weighted by their areas.
    public var absorbing: Bands {
        let faces = [size[1] * size[2], size[0] * size[2], size[0] * size[1]]
        return Bands(
            Bands.frequencies.indices.map { band in
                var sum = 0.0
                for axis in faces.indices { sum += faces[axis] * (near[axis].values[band] + far[axis].values[band]) }
                return sum / area
            }
        )
    }

    /// The air's attenuation in each band, in nepers of power a metre: 4m in the reverberation formulas.
    var airborne: Bands {
        Bands(Bands.frequencies.map { air.attenuation(at: $0) * Bands.nepers })
    }

    /// Sabine's reverberation time, the time each band takes to fall 60 dB:
    /// 24 ln 10 × volume / (speed × (area × mean absorption + 4m × volume)).
    public var sabine: Bands {
        let mean = absorbing
        let airborne = airborne
        return Bands(
            Bands.frequencies.indices.map { band in
                24 * Bands.tenfold * volume / (speed * (area * mean.values[band] + 4 * airborne.values[band] * volume))
            }
        )
    }

    /// Eyring's reverberation time: 24 ln 10 × volume / (speed × (−area × ln(1 − mean absorption) + 4m × volume)).
    /// The late tail rings by it.
    public var eyring: Bands {
        let mean = absorbing
        let airborne = airborne
        return Bands(
            Bands.frequencies.indices.map { band in
                let loss = Swift.min(Swift.max(mean.values[band], 1e-6), 1 - 1e-9)
                return 24 * Bands.tenfold * volume / (speed * (-area * Bands.logarithm(1 - loss) + 4 * airborne.values[band] * volume))
            }
        )
    }
}

extension Acoustics.Room {
    /// Every mirror image of the source within `within` seconds of the microphone, in no particular order.
    public func arrivals(from source: Source, to microphone: Microphone, within: Double) -> [Arrival] {
        let reach = speed * within
        let fading = Bands(Bands.frequencies.map { air.attenuation(at: $0) })
        let most = [0, 1, 2].map { Int(reach / size[Ordinal(UInt($0))]) + 1 }
        var arrivals: [Arrival] = []
        for x in (-most[0]...most[0]) {
            for y in (-most[1]...most[1]) {
                for z in (-most[2]...most[2]) {
                    let order = [x, y, z]
                    var image = [0.0, 0.0, 0.0]
                    var gains = [Double](repeating: 1, count: Bands.frequencies.count)
                    var reflections = 0
                    for axis in order.indices {
                        let count = order[axis]
                        image[axis] =
                            count % 2 == 0
                            ? Double(count) * size[Ordinal(UInt(axis))] + source.position[Ordinal(UInt(axis))] : Double(count + 1) * size[Ordinal(UInt(axis))] - source.position[Ordinal(UInt(axis))]
                        let bounces = Int(count.magnitude)
                        reflections += bounces
                        let low = count < 0 ? (bounces + 1) / 2 : bounces / 2
                        let high = count > 0 ? (bounces + 1) / 2 : bounces / 2
                        for band in gains.indices {
                            gains[band] *= Double.math.pow(1 - near[axis].values[band], Double(low) / 2) * Double.math.pow(1 - far[axis].values[band], Double(high) / 2)
                        }
                    }
                    let across = [microphone.position[0] - image[0], microphone.position[1] - image[1], microphone.position[2] - image[2]]
                    let exact = (across[0] * across[0] + across[1] * across[1] + across[2] * across[2]).squareRoot()
                    guard exact <= reach else { continue }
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
                        gains[band] *= common * directed.values[band] * Double.math.pow(10, -fading.values[band] * distance / 20)
                    }
                    arrivals.append(Arrival(delay: exact / speed, distance: exact, reflections: reflections, direction: chosen.direction, from: arriving, gains: Bands(gains)))
                }
            }
        }
        return arrivals
    }
}

extension Acoustics.Room {
    static let taps = 255
    static let lines = 512
    static let wide = 1_023
    static let fine = 2_048
    static let density = 2_000.0

    /// What each microphone hears of each of the source's directions, sample by sample from the moment the sound
    /// leaves: the mirror images up to the mixing time, then a tail.
    public func responses(
        from source: Source,
        to microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) -> [[[Double]]] {
        let ring = eyring
        let longest = ring.values.max() ?? 0
        let half = (Self.wide - 1) / 2
        let lead = (Self.taps - 1) / 2
        let length = Int((mixing + longest * 7 / 6) / interval) + Self.wide
        let directions = source.directivity.directions.count
        var responses = [[[Double]]](
            repeating: [[Double]](repeating: [Double](repeating: 0, count: length), count: directions),
            count: microphones.count
        )
        for (index, microphone) in microphones.enumerated() {
            for arrival in arrivals(from: source, to: microphone, within: mixing) {
                let delay = arrival.delay / interval
                let whole = Int(delay)
                let gains = arrival.gains
                let kernel = Bands.kernel(taps: Self.taps, lines: Self.lines, late: delay - Double(whole), every: interval) { gains.value(at: $0) }
                Self.add(kernel, scaled: 1, into: &responses[index][arrival.direction], late: whole - lead)
            }
        }
        guard !microphones.isEmpty else { return responses }
        let factors = Self.factors(microphones, lines: Self.fine, every: interval, speed: speed)
        let shares = source.shares
        let each = Self.density / Double(directions)
        let level = (4 * Double.pi * speed / (volume * Self.density)).squareRoot()
        for band in Bands.frequencies.indices {
            let seconds = ring.values[band]
            var kernels = [[[Double]]](repeating: [], count: microphones.count)
            for listener in microphones.indices {
                for draw in 0...listener {
                    let kernel = Bands.kernel(taps: Self.wide, lines: Self.fine, late: 0, every: interval) { frequency in
                        let line = Int((frequency * Double(Self.fine) * interval).rounded())
                        return Bands.share(of: band, at: frequency).squareRoot() * factors[line][listener][draw]
                    }
                    kernels[listener].append(kernel.map { $0 * microphones[listener].everywhere })
                }
            }
            for direction in source.directivity.directions.indices {
                let gain = source.directivity.gains[direction].values[band] * (Double(directions) * shares[direction]).squareRoot()
                for draw in microphones.indices {
                    let pulses = Self.velvet(from: mixing, ringing: seconds, each: each, every: interval, using: &generator)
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

    /// What the microphones hear of every source, each through its own responses, and of the room's noise.
    public func heard(
        _ sounds: [Sounding],
        by microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) -> [[Double]] {
        let all = sounds.map { responses(from: $0.source, to: microphones, every: interval, mixing: mixing, using: &generator) }
        var total = 0
        for (sound, responses) in zip(sounds, all) {
            let longest = sound.signals.map(\.count).max() ?? 0
            let reach = responses.first?.first?.count ?? 0
            if longest > 0 && reach > 0 { total = Swift.max(total, longest + reach - 1) }
        }
        var heard = [[Double]](repeating: [Double](repeating: 0, count: total), count: microphones.count)
        guard total > 0 else { return heard }
        // WHY: one transform's plan for the whole call, each signal transformed once for every microphone, and one
        // transform back for each microphone, the microphones and the signals side by side on the cores: a long
        // programme is heard in a fraction of the time a transform of each pair, one after another, takes.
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
        let spectra = Lock<[Int: [Complex.Number<Double>]]>([:])
        DispatchQueue.concurrentPerform(iterations: signals.count) { index in
            guard !signals[index].isEmpty else { return }
            let made = spectrum(signals[index])
            spectra.withLock { $0[index] = made }
        }
        let made = spectra.withLock { $0 }
        let first = sounds.indices.map { place in sounds[..<place].reduce(0) { $0 + $1.signals.count } }
        let done = Lock<[Int: [Double]]>([:])
        DispatchQueue.concurrentPerform(iterations: microphones.count) { [all] index in
            var sum: [Complex.Number<Double>] = []
            for (place, sound) in sounds.enumerated() {
                let each = all[place][index]
                var paths: [(Int, [Double])] = []
                if sound.signals.count == 1 {
                    var summed = [Double](repeating: 0, count: each.first?.count ?? 0)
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
            guard !sum.isEmpty else { return }
            do {
                let back = try transform.inverse(real: sum)
                done.withLock { $0[index] = Swift.Array(back.prefix(length)) }
            } catch {
                preconditionFailure("A transform of \(size) samples")
            }
        }
        for (index, back) in done.withLock({ $0 }) {
            for place in back.indices { heard[index][place] += back[place] }
        }
        if let noise {
            let floor = Self.noise(noise, for: microphones, count: total, every: interval, speed: speed, using: &generator)
            for index in heard.indices { for place in heard[index].indices { heard[index][place] += floor[index][place] } }
        }
        return heard
    }

    /// What the microphones hear of one source.
    public func heard(
        _ signals: [[Double]],
        from source: Source,
        by microphones: [Microphone],
        every interval: Double,
        mixing: Double = 0.08,
        using generator: inout some RandomNumberGenerator
    ) -> [[Double]] {
        heard([Sounding(source, signals)], by: microphones, every: interval, mixing: mixing, using: &generator)
    }
}

extension Acoustics.Room {
    /// For each line of the fine grid, a lower-triangular L with L Lᵀ the microphones' coherence matrix, so that
    /// microphone m hearing Σⱼ Lₘⱼ zⱼ of independent draws zⱼ hears as alike as the field makes it.
    static func factors(_ microphones: [Microphone], lines: Int, every interval: Double, speed: Double) -> [[[Double]]] {
        let count = microphones.count
        return (0...lines / 2).map { line in
            let frequency = Double(line) / (Double(lines) * interval)
            var matrix = [[Double]](repeating: [Double](repeating: 0, count: count), count: count)
            for row in matrix.indices {
                matrix[row][row] = 1
                for column in 0..<row {
                    let alike = Swift.min(Swift.max(Microphone.coherence(microphones[row], microphones[column], at: frequency, speed: speed), -1), 1)
                    matrix[row][column] = alike
                    matrix[column][row] = alike
                }
            }
            var factor = [[Double]](repeating: [Double](repeating: 0, count: count), count: count)
            for row in factor.indices {
                for column in 0...row {
                    var sum = matrix[row][column]
                    for inner in 0..<column { sum -= factor[row][inner] * factor[column][inner] }
                    if row == column {
                        factor[row][row] = Swift.max(sum, 0).squareRoot()
                    } else {
                        factor[row][column] = factor[column][column] > 1e-9 ? sum / factor[column][column] : 0
                    }
                }
            }
            return factor
        }
    }

    /// Noise of the given octave-band levels (decibels re 20 µPa), heard by each microphone from everywhere and
    /// as alike between them as a diffuse field makes it. Its spectral density is the band's mean square over
    /// the band's width, f / √2, drawn in decibels straight between bands on the octave scale.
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
                    return (density / (2 * interval)).squareRoot() * factors[line][listener][index]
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

    /// Σ signal ⊛ response over the pairs, its first `count` samples, by one transform of each.
    static func convolve(_ paths: [([Double], [Double])], count: Int) -> [Double] {
        let needed = paths.map { $0.0.count + $0.1.count - 1 }.max() ?? 0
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

    static func velvet(from start: Double, ringing: Double, each: Double, every interval: Double, using generator: inout some RandomNumberGenerator) -> [(place: Int, sign: Double)] {
        let cell = 1 / (each * interval)
        let first = start / interval
        let cells = Int(ringing * 70 / 60 / interval / cell)
        var pulses: [(place: Int, sign: Double)] = []
        pulses.reserveCapacity(Swift.max(cells, 0))
        var index = 0
        while index < cells {
            let offset: Double = generator.unit()
            let coin: Double = generator.unit()
            pulses.append((Int(first + (Double(index) + offset) * cell), coin < 0.5 ? -1 : 1))
            index += 1
        }
        return pulses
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
    /// A chamber for music: 11 × 8 × 5 m, wooden lining on the walls, a stage floor and a ceiling of wood on studs,
    /// in air at 20 °C and 50 % humidity. Eyring's time is about 1.2 s at 500 Hz and 1.6 s at 1 kHz.
    ///
    /// Chosen to stand where swift-sound's `Sound.Room.chamber` (1.2 s) stood under the films' music, from the
    /// published coefficients of `Material`; no measured hall is copied.
    public static var chamber: Self {
        Self(
            size: Vector(x: 11, y: 8, z: 5),
            walls: Material.woodenLining,
            floor: Material.stageFloor,
            ceiling: Material.woodOnStuds,
            air: ISO.`9613`.`1`.Atmosphere(temperature: 293.15, humidity: 50)
        )
    }

    /// A parlour: 5 × 4 × 2.7 m, plastered walls and ceiling and a carpeted floor, in air at 20 °C and 50 %
    /// humidity. Eyring's time is about 0.8 s at 500 Hz and 0.55 s at 1 kHz.
    ///
    /// Chosen to stand where swift-sound's 0.7 s room stood under the films' indoor foley.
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
