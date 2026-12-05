import Acoustics_Room
import Foundation
import Fourier
import Testing

enum `Acoustics.Room Tests` {}

extension `Acoustics.Room Tests` {
    @Suite struct Bands {}
    @Suite struct Reverberation {}
    @Suite struct Early {}
    @Suite struct Directivity {}
    @Suite struct Microphones {}
    @Suite struct Late {}
    @Suite struct Noise {}

    struct Seeded: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9e37_79b9_7f4a_7c15
            var z = state
            z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
            z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
            return z ^ (z >> 31)
        }
    }

    typealias Room = Acoustics.Room
    static let rate = 48_000.0
    static let interval = 1 / rate
    static let air = ISO.`9613`.`1`.Atmosphere(temperature: 293.15, humidity: 50)
    static let up = Vector<3, Double>(x: 0, y: 0, z: 1)

    static func box(walls: Double, floor: Double, ceiling: Double, noise: Room.Bands? = nil) -> Room {
        Room(size: Vector(x: 9, y: 7, z: 4), walls: .init(repeating: walls), floor: .init(repeating: floor), ceiling: .init(repeating: ceiling), air: air, noise: noise)
    }

    static func click(_ room: Room, _ source: Room.Source, _ microphones: [Room.Microphone], seed: UInt64 = 5) -> [[Double]] {
        var generator = Seeded(state: seed)
        return room.heard(source.directivity.directions.map { _ in [1.0] }, from: source, by: microphones, every: interval, using: &generator)
    }

    /// The octaves around a frequency, weighted by cos² of the distance in octaves and zero `width` octaves away,
    /// by the transform; smooth, so that it smears nothing far in time.
    static func band(_ signal: [Double], around center: Double, width: Double = 1) throws(Fourier.Error) -> [Double] {
        var size = 1
        while size < signal.count { size *= 2 }
        let transform = try Fourier.Transform<Double>(count: Cardinal(UInt(size)))
        var spectrum = try transform.forward(real: signal + [Double](repeating: 0, count: size - signal.count))
        for bin in spectrum.indices {
            let frequency = Double(bin) * rate / Double(size)
            let octaves = frequency > 0 ? abs(log2(frequency / center)) : 1
            let weight = octaves < width ? pow(cos(Double.pi / 2 * octaves / width), 2) : 0
            spectrum[bin] = Complex.Number(spectrum[bin].real.value * weight, spectrum[bin].imaginary.value * weight)
        }
        return Array(try transform.inverse(real: spectrum).prefix(signal.count))
    }

    /// The time to fall 60 dB, from Schroeder's backward integral between −5 and −25 dB by least squares.
    static func decay(_ signal: [Double], from start: Int) -> Double {
        var remaining = [Double](repeating: 0, count: signal.count - start)
        var sum = 0.0
        for index in signal.indices[start...].reversed() {
            sum += signal[index] * signal[index]
            remaining[index - start] = sum
        }
        let total = remaining[0]
        var points: [(Double, Double)] = []
        for (index, value) in remaining.enumerated() {
            let level = 10 * log10(value / total)
            if level <= -5 && level >= -25 { points.append((Double(index) * interval, level)) }
        }
        let n = Double(points.count)
        let mx = points.reduce(0) { $0 + $1.0 } / n
        let my = points.reduce(0) { $0 + $1.1 } / n
        let slope = points.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / points.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
        return -60 / slope
    }

    /// The in-phase coherence of two signals at the given frequencies, by Welch's method: Hann windows of 2048
    /// samples overlapping by half.
    static func coherence(_ first: [Double], _ second: [Double], at frequencies: [Double]) throws(Fourier.Error) -> [Double] {
        let size = 2_048
        let transform = try Fourier.Transform<Double>(count: Cardinal(UInt(size)))
        let window = (0..<size).map { 0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(size)) }
        var cross = [Double](repeating: 0, count: size / 2 + 1)
        var one = cross
        var two = cross
        var start = 0
        while start + size <= Swift.min(first.count, second.count) {
            let a = try transform.forward(real: (0..<size).map { first[start + $0] * window[$0] })
            let b = try transform.forward(real: (0..<size).map { second[start + $0] * window[$0] })
            for bin in cross.indices {
                let ar = a[bin].real.value
                let ai = a[bin].imaginary.value
                let br = b[bin].real.value
                let bi = b[bin].imaginary.value
                cross[bin] += ar * br + ai * bi
                one[bin] += ar * ar + ai * ai
                two[bin] += br * br + bi * bi
            }
            start += size / 2
        }
        return frequencies.map { frequency in
            let center = Int((frequency * Double(size) / rate).rounded())
            let bins = (center - 3)...(center + 3)
            let c = bins.reduce(0) { $0 + cross[$1] }
            let p = bins.reduce(0) { $0 + one[$1] }
            let q = bins.reduce(0) { $0 + two[$1] }
            return c / (p * q).squareRoot()
        }
    }

    static func power(_ signal: [Double], at frequency: Double) throws(Fourier.Error) -> Double {
        let size = 2_048
        let transform = try Fourier.Transform<Double>(count: Cardinal(UInt(size)))
        let window = (0..<size).map { 0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(size)) }
        let energy = window.reduce(0) { $0 + $1 * $1 }
        var sum = 0.0
        var count = 0
        var start = 0
        let center = Int((frequency * Double(size) / rate).rounded())
        while start + size <= signal.count {
            let a = try transform.forward(real: (0..<size).map { signal[start + $0] * window[$0] })
            a[(center - 5)...(center + 5)].forEach { sum += $0.real.value * $0.real.value + $0.imaginary.value * $0.imaginary.value }
            count += 11
            start += size / 2
        }
        return 2 * sum / Double(count) / (energy * rate)
    }
}

extension `Acoustics.Room Tests`.Bands {
    @Test func `The bands share every frequency out whole`() {
        let whole = Acoustics.Room.Bands(repeating: 1)
        for frequency in [20.0, 125, 180, 707, 3_000, 8_000, 20_000] {
            #expect(abs(whole.value(at: frequency) - 1) < 1e-12)
        }
    }

    @Test func `A value between two bands is drawn straight between them on the octave scale`() {
        let bands = Acoustics.Room.Bands([1, 2, 3, 4, 5, 6, 7])
        #expect(bands.value(at: 50) == 1 && bands.value(at: 16_000) == 7)
        #expect(abs(bands.value(at: 125 * 2.0.squareRoot()) - 1.5) < 1e-12)
    }

    @Test func `A room of published surfaces absorbs by their areas`() {
        let room = Acoustics.Room(
            size: Vector(x: 20, y: 15, z: 10),
            walls: Acoustics.Room.Material.limestone,
            floor: Acoustics.Room.Material.audience,
            ceiling: Acoustics.Room.Material.woodenLining,
            air: `Acoustics.Room Tests`.air
        )
        let expected = (2 * (15 * 10 + 20 * 10) * 0.04 + 300 * 0.96 + 300 * 0.15) / room.area
        #expect(abs(room.absorbing.values[3] - expected) < 1e-12)
    }
}

extension `Acoustics.Room Tests`.Reverberation {
    @Test func `Sabine's and Eyring's times are their formulas, and meet as absorption vanishes`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.2, floor: 0.2, ceiling: 0.2)
        let m = room.air.attenuation(at: 1_000) * log(10) / 10
        let sabine = 24 * log(10) * room.volume / (room.speed * (room.area * 0.2 + 4 * m * room.volume))
        let eyring = 24 * log(10) * room.volume / (room.speed * (-room.area * log(0.8) + 4 * m * room.volume))
        #expect(abs(room.sabine.values[3] - sabine) < 1e-9)
        #expect(abs(room.eyring.values[3] - eyring) < 1e-9)
        #expect(room.eyring.values[6] < room.eyring.values[3])
        let still = `Acoustics.Room Tests`.box(walls: 0.005, floor: 0.005, ceiling: 0.005)
        #expect(abs(still.eyring.values[0] / still.sabine.values[0] - 1) < 0.003)
        #expect(room.eyring.values[0] < room.sabine.values[0])
        #expect(abs(room.speed - 343.2) < 1e-12)
    }

    @Test(arguments: [0.1, 0.3])
    func `The mirror images carry the energy the walls and the air leave, and outlast Eyring's rule`(absorption: Double) {
        let room = `Acoustics.Room Tests`.box(walls: absorption, floor: absorption, ceiling: absorption)
        let source = Acoustics.Room.Source(at: Point(x: 2.3, y: 3.1, z: 1.2))
        let arrivals = room.arrivals(from: source, to: .init(at: Point(x: 6.1, y: 4.4, z: 1.7)), within: 0.5)
        let width = 0.05
        var bins = [Double](repeating: 0, count: 10)
        for arrival in arrivals where Int(arrival.delay / width) < bins.count {
            bins[Int(arrival.delay / width)] += arrival.gains.values[3] * arrival.gains.values[3]
        }
        // At time t an image lies c t away in direction u, having met c t |uₓ| / Lₓ + … surfaces: the mean over
        // directions of what the walls and the air leave, at the rate 4π c / V the images arrive in power.
        let size = [9.0, 7, 4]
        let air = room.air.attenuation(at: 1_000)
        func expected(_ time: Double) -> Double {
            var sum = 0.0
            let heights = 200
            let turns = 200
            (0..<heights).forEach { h in
                let z = -1 + (Double(h) + 0.5) * 2 / Double(heights)
                let flat = (1 - z * z).squareRoot()
                (0..<turns).forEach { t in
                    let angle = (Double(t) + 0.5) * 2 * Double.pi / Double(turns)
                    let met = room.speed * time * (abs(flat * cos(angle)) / size[0] + abs(flat * sin(angle)) / size[1] + abs(z) / size[2])
                    sum += pow(1 - absorption, met)
                }
            }
            return 4 * Double.pi * room.speed / room.volume * sum / Double(heights * turns) * pow(10, -air * room.speed * time / 10)
        }
        for bin in bins.indices.dropFirst(2) {
            let middle = (Double(bin) + 0.5) * width
            let want = (0..<10).reduce(0.0) { $0 + expected(Double(bin) * width + (Double($1) + 0.5) * width / 10) } * width / 10
            #expect(abs(bins[bin] / want - 1) < 0.1, "\(middle) s: \(bins[bin]) against \(want)")
        }
        let late = 10 * log10(bins[2] / bins[bins.endIndex - 1]) / (Double(bins.count - 3) * width)
        #expect(60 / late > room.eyring.values[3])
    }

    @Test func `The tail falls as Eyring's rule says, and as Sabine's where the room is live`() throws {
        for absorption in [0.04, 0.25] {
            let room = `Acoustics.Room Tests`.box(walls: absorption, floor: absorption, ceiling: absorption)
            var generator = `Acoustics.Room Tests`.Seeded(state: 3)
            let responses = room.responses(
                from: .init(at: Point(x: 2.3, y: 3.1, z: 1.2)),
                to: [.init(at: Point(x: 6.1, y: 4.4, z: 1.7))],
                every: `Acoustics.Room Tests`.interval,
                using: &generator
            )
            let response = responses[0][0]
            let gated = response.indices.map { $0 < Int(0.09 * `Acoustics.Room Tests`.rate) ? 0 : response[$0] }
            let banded = try `Acoustics.Room Tests`.band(gated, around: 1_000)
            let measured = `Acoustics.Room Tests`.decay(banded, from: Int(0.1 * `Acoustics.Room Tests`.rate))
            #expect(abs(measured / room.eyring.values[3] - 1) < 0.05, "\(measured) against Eyring's \(room.eyring.values[3])")
            if absorption < 0.1 {
                #expect(abs(measured / room.sabine.values[3] - 1) < 0.05, "\(measured) against Sabine's \(room.sabine.values[3])")
            }
        }
    }
}

extension `Acoustics.Room Tests`.Early {
    @Test func `Each mirror image arrives late by its distance from the microphone`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.1, floor: 0.1, ceiling: 0.1)
        let s = [2.3, 3.1, 1.2]
        let m = [6.1, 4.4, 1.7]
        let size = [9.0, 7, 4]
        let arrivals = room.arrivals(from: .init(at: Point(x: s[0], y: s[1], z: s[2])), to: .init(at: Point(x: m[0], y: m[1], z: m[2])), within: 0.06)
        var images: [([Double], Int)] = [(s, 0)]
        for axis in s.indices {
            var low = s
            low[axis] = -s[axis]
            var high = s
            high[axis] = 2 * size[axis] - s[axis]
            images += [(low, 1), (high, 1)]
        }
        for (image, reflections) in images {
            let distance = sqrt(zip(image, m).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) })
            #expect(arrivals.contains { abs($0.delay - distance / room.speed) < 1e-12 && $0.reflections == reflections })
        }
        /// The coordinate along `axis` of the source's image `n` reflections over.
        func coordinate(_ n: Int, _ axis: Int) -> Double {
            if n % 2 == 0 {
                return Double(n) * size[axis] + s[axis]
            }
            return Double(n + 1) * size[axis] - s[axis]
        }
        var lattice = 0
        (-20...20).forEach { x in
            (-20...20).forEach { y in
                (-20...20).forEach { z in
                    let image: [Double] = [coordinate(x, 0), coordinate(y, 1), coordinate(z, 2)]
                    let distance = sqrt(zip(image, m).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) })
                    if distance <= room.speed * 0.06 { lattice += 1 }
                }
            }
        }
        #expect(arrivals.count == lattice)
    }

    @Test func `With nothing sent back, the sound arrives once, late by its distance and weaker by it`() {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 1, ceiling: 1)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
        let heard = `Acoustics.Room Tests`.click(room, source, [.init(at: Point(x: 5, y: 3, z: 1))])[0]
        let peak = heard.indices.max { abs(heard[$0]) < abs(heard[$1]) }!
        #expect(abs(Double(peak) - 3 / room.speed * 48_000) <= 1)
        let fading = pow(10, -room.air.attenuation(at: 125) * 3 / 20)
        #expect(abs(heard.reduce(0, +) / (fading / 3) - 1) < 2e-4)
    }

    @Test func `The air takes from each band what ISO 9613-1 says over the path`() {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 1, ceiling: 1)
        let arrival = room.arrivals(from: .init(at: Point(x: 0.5, y: 3, z: 2)), to: .init(at: Point(x: 8.5, y: 3, z: 2)), within: 0.1).filter { $0.reflections == 0 }
        #expect(arrival.count == 1)
        for (band, frequency) in Acoustics.Room.Bands.frequencies.enumerated() {
            #expect(abs(arrival[0].gains.values[band] - pow(10, -room.air.attenuation(at: frequency) * 8 / 20) / 8) < 1e-12)
        }
    }

    @Test func `A hard floor sends one more arrival, from the source's mirror image under it`() {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 0, ceiling: 1)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
        let heard = `Acoustics.Room Tests`.click(room, source, [.init(at: Point(x: 5, y: 3, z: 1.5))])[0]
        let direct = (9 + 0.25).squareRoot()
        let mirrored = (9 + 6.25).squareRoot()
        func fading(_ distance: Double) -> Double { pow(10, -room.air.attenuation(at: 125) * distance / 20) / distance }
        #expect(abs(heard[..<3_600].reduce(0, +) / (fading(direct) + fading(mirrored)) - 1) < 2e-4)
        let late = Int(mirrored / room.speed * 48_000)
        #expect(abs(heard[late]) + abs(heard[late + 1]) > 0.1)
    }
}

extension `Acoustics.Room Tests`.Directivity {
    @Test func `A microphone hears nothing from the side it is deaf to, and a source sounds by its nearest direction`() {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 1, ceiling: 1)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
        let eight = Acoustics.Room.Microphone(at: Point(x: 5, y: 3, z: 1), facing: Vector(x: 0, y: 1, z: 0), round: Acoustics.Room.Microphone.Pattern.eight)
        #expect(`Acoustics.Room Tests`.click(room, source, [eight])[0].allSatisfy { abs($0) < 1e-12 })
        let both = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: [`Acoustics.Room Tests`.up, Vector(x: 0, y: 0, z: -1)]))
        var generator = `Acoustics.Room Tests`.Seeded(state: 1)
        let above = room.heard([[1], [0]], from: both, by: [.init(at: Point(x: 2, y: 3, z: 3))], every: `Acoustics.Room Tests`.interval, using: &generator)[0]
        let below = room.heard([[0], [1]], from: both, by: [.init(at: Point(x: 2, y: 3, z: 3))], every: `Acoustics.Room Tests`.interval, using: &generator)[0]
        #expect(above.contains { abs($0) > 0.1 })
        #expect(below.allSatisfy { abs($0) < 1e-12 })
    }

    @Test func `A direction's gain per band shapes what leaves that way`() {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 1, ceiling: 1)
        let shaped = Acoustics.Room.Bands([1, 1.5, 2, 2.5, 3, 3.5, 4])
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(directions: [Vector(x: 1, y: 0, z: 0)], gains: [shaped]))
        let plain = room.arrivals(from: .init(at: Point(x: 2, y: 3, z: 1)), to: .init(at: Point(x: 5, y: 3, z: 1)), within: 0.1)[0]
        let directed = room.arrivals(from: source, to: .init(at: Point(x: 5, y: 3, z: 1)), within: 0.1)[0]
        for band in shaped.values.indices {
            #expect(abs(directed.gains.values[band] - shaped.values[band] * plain.gains.values[band]) < 1e-15)
        }
    }

    @Test func `Each direction sends into its share of the sphere`() {
        let axes: [Vector<3, Double>] = [.init(x: 1, y: 0, z: 0), .init(x: -1, y: 0, z: 0), .init(x: 0, y: 1, z: 0), .init(x: 0, y: -1, z: 0), .init(x: 0, y: 0, z: 1), .init(x: 0, y: 0, z: -1)]
        let six = Acoustics.Room.Source(at: Point(x: 1, y: 1, z: 1), radiating: .init(toward: axes))
        for share in six.shares { #expect(abs(share - 1.0 / 6) < 2e-3) }
        #expect(abs(six.shares.reduce(0, +) - 1) < 1e-12)
        let kettle = Acoustics.Room.Source(at: Point(x: 1, y: 1, z: 1), above: 0, shade: 0)
        #expect(abs(kettle.shares[0] - 0.5) < 1e-12)
    }

    @Test func `The tail carries the source's power over the sphere`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.15, floor: 0.15, ceiling: 0.15)
        let microphone = Acoustics.Room.Microphone(at: Point(x: 6, y: 4, z: 1.5))
        func tail(_ source: Acoustics.Room.Source, _ signals: [[Double]]) -> Double {
            var total = 0.0
            for seed in [0, 1, 2, 3] {
                var generator = `Acoustics.Room Tests`.Seeded(state: UInt64(seed))
                let heard = room.heard(signals, from: source, by: [microphone], every: `Acoustics.Room Tests`.interval, using: &generator)[0]
                total += heard[Int(0.1 * 48_000)..<Int(0.4 * 48_000)].reduce(0) { $0 + $1 * $1 }
            }
            return total
        }
        let omni = tail(.init(at: Point(x: 2, y: 3, z: 1)), [[1]])
        let half = tail(.init(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: [`Acoustics.Room Tests`.up, Vector(x: 0, y: 0, z: -1)])), [[1], [0]])
        let louder = tail(.init(at: Point(x: 2, y: 3, z: 1), radiating: .init(directions: [`Acoustics.Room Tests`.up], gains: [.init(repeating: 2)])), [[1]])
        #expect(abs(half / omni - 0.5) < 0.08)
        #expect(abs(louder / omni - 4) < 0.6)
    }
}

extension `Acoustics.Room Tests`.Microphones {
    typealias Microphone = Acoustics.Room.Microphone

    @Test func `The hypercardioid hears least of everywhere, the supercardioid least from behind`() {
        func factor(_ a: Double) -> Double { 1 / (a * a + (1 - a) * (1 - a) / 3) }
        func ratio(_ a: Double) -> Double {
            let b = 1 - a
            let front = a * a + a * b + b * b / 3
            let back = a * a - a * b + b * b / 3
            return front / back
        }
        let grid = (1..<10_000).map { Double($0) / 10_000 }
        #expect(abs(grid.max { factor($0) < factor($1) }! - Microphone.Pattern.hypercardioid) < 2e-4)
        #expect(abs(grid.max { ratio($0) < ratio($1) }! - Microphone.Pattern.supercardioid) < 2e-4)
        #expect(abs(factor(Microphone.Pattern.hypercardioid) - 4) < 1e-12)
        let cardioid = Microphone(at: Point(x: 0, y: 0, z: 0), round: Microphone.Pattern.cardioid)
        #expect(abs(cardioid.everywhere - (1.0 / 3).squareRoot()) < 1e-12)
    }

    @Test func `Two omnis are as alike as sin(kd) over kd`() {
        let first = Microphone(at: Point(x: 1, y: 1, z: 1))
        let second = Microphone(at: Point(x: 1.3, y: 1.4, z: 1))
        for frequency in stride(from: 0.0, through: 20_000, by: 37) {
            let x = 2 * Double.pi * frequency * 0.5 / 343.2
            let expected = x == 0 ? 1 : sin(x) / x
            #expect(abs(Microphone.coherence(first, second, at: frequency, speed: 343.2) - expected) < 1e-12)
        }
    }

    @Test func `Any first-order pair is as alike as the mean over the sphere says`() {
        let pairs = [
            Microphone.pair(at: Point(x: 0, y: 0, z: 0), facing: Vector(x: 1, y: 0, z: 0), spacing: 0.17, angle: 110 * Double.pi / 180, round: Microphone.Pattern.cardioid),
            Microphone.pair(at: Point(x: 0, y: 0, z: 0), facing: Vector(x: 0, y: 1, z: 0), spacing: 0, angle: Double.pi / 2, round: Microphone.Pattern.eight),
            [Microphone(at: Point(x: 0, y: 0, z: 0), facing: Vector(x: 0, y: 0.6, z: 0.8), round: 0.3), Microphone(at: Point(x: 0.2, y: -0.1, z: 0.25), facing: Vector(x: 1, y: 0, z: 0), round: 0.7)],
        ]
        for pair in pairs {
            let across = [pair[1].position[0] - pair[0].position[0], pair[1].position[1] - pair[0].position[1], pair[1].position[2] - pair[0].position[2]]
            for frequency in [0.0, 300, 1_000, 3_000] {
                let k = 2 * Double.pi * frequency / 343.2
                var cross = 0.0
                var one = 0.0
                var two = 0.0
                let heights = 400
                let turns = 400
                (0..<heights).forEach { h in
                    let z = -1 + (Double(h) + 0.5) * 2 / Double(heights)
                    let flat = (1 - z * z).squareRoot()
                    (0..<turns).forEach { t in
                        let angle = (Double(t) + 0.5) * 2 * Double.pi / Double(turns)
                        let u = Vector<3, Double>(x: flat * cos(angle), y: flat * sin(angle), z: z)
                        let a = pair[0].gain(from: u)
                        let b = pair[1].gain(from: u)
                        cross += a * b * cos(k * (across[0] * u[0] + across[1] * u[1] + across[2] * u[2]))
                        one += a * a
                        two += b * b
                    }
                }
                let expected = cross / (one * two).squareRoot()
                #expect(abs(Microphone.coherence(pair[0], pair[1], at: frequency, speed: 343.2) - expected) < 2e-4)
            }
        }
    }
}

extension `Acoustics.Room Tests`.Late {
    @Test func `The tail starts at the strength the mirror images would have and dies as the room rings`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.15, floor: 0.15, ceiling: 0.15)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
        let heard = `Acoustics.Room Tests`.click(room, source, [.init(at: Point(x: 6, y: 4, z: 1.5))])[0]
        func energy(_ from: Double, _ to: Double) -> Double {
            heard[Int(from * 48_000)..<Int(to * 48_000)].reduce(0) { $0 + $1 * $1 }
        }
        let rate = 4 * Double.pi * room.speed / room.volume
        func expected(_ ring: Double) -> Double { rate * ring / 13.816 * (exp(-13.816 * 0.1 / ring) - exp(-13.816 * 0.2 / ring)) }
        let rings = room.eyring.values
        #expect(energy(0.1, 0.2) > 0.7 * expected(rings.min()!) && energy(0.1, 0.2) < 1.3 * expected(rings.max()!))
    }

    @Test func `Two microphones hear tails as alike as a diffuse field makes them`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.05, floor: 0.05, ceiling: 0.05)
        let pairs = [
            [Acoustics.Room.Microphone(at: Point(x: 6, y: 4, z: 1.5)), .init(at: Point(x: 6, y: 4.25, z: 1.5))],
            Acoustics.Room.Microphone.pair(
                at: Point(x: 6, y: 4, z: 1.5),
                facing: Vector(x: -1, y: 0, z: 0),
                spacing: 0.17,
                angle: 110 * Double.pi / 180,
                round: Acoustics.Room.Microphone.Pattern.cardioid
            ),
        ]
        let frequencies = [200.0, 400, 600, 800, 1_000, 1_500, 2_000, 3_000]
        let rise = 6.908 / room.eyring.values[3]
        for pair in pairs {
            var first: [Double] = []
            var second: [Double] = []
            for seed in [0, 1, 2, 3] {
                var generator = `Acoustics.Room Tests`.Seeded(state: UInt64(seed))
                let responses = room.responses(from: .init(at: Point(x: 2, y: 3, z: 1)), to: pair, every: `Acoustics.Room Tests`.interval, using: &generator)
                for place in responses[0][0].indices[Int(0.1 * 48_000)..<Int(2.5 * 48_000)] {
                    let lift = exp(rise * Double(place) / 48_000)
                    first.append(responses[0][0][place] * lift)
                    second.append(responses[1][0][place] * lift)
                }
            }
            let measured = try `Acoustics.Room Tests`.coherence(first, second, at: frequencies)
            for (frequency, value) in zip(frequencies, measured) {
                let expected = Acoustics.Room.Microphone.coherence(pair[0], pair[1], at: frequency, speed: room.speed)
                #expect(abs(value - expected) < 0.06, "\(frequency) Hz: \(value) against \(expected)")
            }
        }
    }

    @Test func `Two microphones in one place hear the same, and the same draws give the same room`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.15, floor: 0.15, ceiling: 0.15)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
        let one = Acoustics.Room.Microphone(at: Point(x: 6, y: 4, z: 1.5))
        let same = `Acoustics.Room Tests`.click(room, source, [one, one])
        #expect(zip(same[0], same[1]).allSatisfy { abs($0 - $1) < 1e-12 })
        #expect(`Acoustics.Room Tests`.click(room, source, [one], seed: 9) == `Acoustics.Room Tests`.click(room, source, [one], seed: 9))
        #expect(`Acoustics.Room Tests`.click(room, source, [one], seed: 9) != `Acoustics.Room Tests`.click(room, source, [one], seed: 10))
    }

    @Test func `Each source is heard through its own room, with no shared bus`() {
        let room = `Acoustics.Room Tests`.box(walls: 0.2, floor: 0.2, ceiling: 0.2)
        let microphones = Acoustics.Room.Microphone.pair(at: Point(x: 6, y: 4, z: 1.5), facing: Vector(x: -1, y: 0, z: 0), spacing: 0.3, angle: Double.pi / 2, round: 0.5)
        let first = Acoustics.Room.Sounding(.init(at: Point(x: 2, y: 3, z: 1)), [[1, 0.5, -0.25]])
        let second = Acoustics.Room.Sounding(.init(at: Point(x: 3, y: 5, z: 1.2)), [[0, 0, 1]])
        var together = `Acoustics.Room Tests`.Seeded(state: 4)
        let both = room.heard([first, second], by: microphones, every: `Acoustics.Room Tests`.interval, using: &together)
        var apart = `Acoustics.Room Tests`.Seeded(state: 4)
        let one = room.heard([first], by: microphones, every: `Acoustics.Room Tests`.interval, using: &apart)
        let other = room.heard([second], by: microphones, every: `Acoustics.Room Tests`.interval, using: &apart)
        for index in both.indices {
            for place in both[index].indices {
                #expect(abs(both[index][place] - one[index][place] - other[index][place]) < 1e-9)
            }
        }
    }
}

extension `Acoustics.Room Tests`.Noise {
    @Test func `The room's noise has the density its levels give, and is as alike between microphones as a diffuse field`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.2, floor: 0.2, ceiling: 0.2, noise: .init(Acoustics.Room.Bands.frequencies.map { 20 + 10 * log10($0 / 1_000) }))
        let microphones = [Acoustics.Room.Microphone(at: Point(x: 6, y: 4, z: 1.5)), .init(at: Point(x: 6, y: 4.2, z: 1.5))]
        var generator = `Acoustics.Room Tests`.Seeded(state: 2)
        let heard = room.heard([.init(.init(at: Point(x: 2, y: 3, z: 1)), [[Double](repeating: 0, count: 200_000)])], by: microphones, every: `Acoustics.Room Tests`.interval, using: &generator)
        for frequency in [250.0, 707, 1_000, 4_000] {
            let expected = 4e-10 * pow(10, room.noise!.values[3] / 10) / (1_000 / 2.0.squareRoot())
            let measured = try `Acoustics.Room Tests`.power(heard[0], at: frequency)
            #expect(abs(measured / expected - 1) < 0.1, "\(frequency) Hz: \(measured) against \(expected)")
        }
        let frequencies = [300.0, 600, 900, 1_200, 2_000]
        let measured = try `Acoustics.Room Tests`.coherence(heard[0], heard[1], at: frequencies)
        for (frequency, value) in zip(frequencies, measured) {
            let expected = Acoustics.Room.Microphone.coherence(microphones[0], microphones[1], at: frequency, speed: room.speed)
            #expect(abs(value - expected) < 0.1, "\(frequency) Hz: \(value) against \(expected)")
        }
    }
}
