import Acoustics_Room
import Foundation
import Testing

extension `Acoustics.Room Tests` {
    /// The hall the sound bench's `stroke` heard the kettledrum in, its size and absorptions fitted to the
    /// reference strokes' decays: 40 × 25 × 16 m, air at 293.15 K and 50 % humidity. The drum sits on its kettle,
    /// sending nothing lower than 0.2 up (the lowest of its tilts, 78°, leaves 0.21 up) and a shade of 0.35 below;
    /// it is heard in 13 directions and by a pair of omnis.
    enum Hall {
        static let room = Acoustics.Room(
            size: Vector(x: 40, y: 25, z: 16),
            walls: .init([0.24, 0.22, 0.21, 0.22, 0.28, 0.44, 0.58]),
            floor: .init([0.30, 0.36, 0.42, 0.46, 0.50, 0.52, 0.52]),
            ceiling: .init([0.26, 0.23, 0.21, 0.22, 0.28, 0.44, 0.58]),
            air: ISO.`9613`.`1`.Atmosphere(temperature: 293.15, humidity: 50)
        )

        /// Straight up, then tilted 25°, 50° and 78° from it at 0°, 90°, 180° and 270° around.
        static let directions: [Vector<3, Double>] =
            [Vector(x: 0, y: 0, z: 1)]
            + [25.0, 50, 78].flatMap { tilt in
                [0.0, 90, 180, 270].map { turn in
                    let t = tilt * Double.pi / 180
                    let a = turn * Double.pi / 180
                    return Vector(x: sin(t) * cos(a), y: sin(t) * sin(a), z: cos(t))
                }
            }

        static let source = Acoustics.Room.Source(at: Point(x: 8, y: 14, z: 0.85), radiating: .init(toward: directions), above: 0.2, shade: 0.35)

        static let microphones = [
            Acoustics.Room.Microphone(at: Point(x: 10.1, y: 13.5, z: 2.1)),
            Acoustics.Room.Microphone(at: Point(x: 9.6, y: 16.1, z: 2.3)),
        ]
    }
}

extension `Acoustics.Room Tests`.Reverberation {
    /// Each band of the tail rings by its own Eyring time with the air. Between band centres the room draws its
    /// bands straight on the octave scale, so a filter around a centre also hears a little of the neighbouring bands
    /// at their own times, and the slower one outlasts the rest. The expected time is therefore the one Schroeder's
    /// integral gives for that mixture: each band's share under the filter's power, dying by that band's Eyring
    /// time. It departs from the band's own Eyring time by under 1 % up to 1 kHz, where neighbours ring alike, 3 % at
    /// 2 kHz, 16 % at 4 kHz and 25 % at 8 kHz, where the air makes them differ. The 5 % allowed is for the tail's random
    /// draws, as in the 1 kHz test above.
    @Test func `The bench's hall rings in every band by Eyring's formula with the air`() throws {
        typealias Tests = `Acoustics.Room Tests`
        let hall = Tests.Hall.self
        let room = hall.room
        let size = [40.0, 25, 16]
        let volume = size[0] * size[1] * size[2]
        let walls = 2 * (size[0] + size[1]) * size[2]
        let flat = size[0] * size[1]
        let area = walls + 2 * flat
        let speed = 343.2
        let absorptions = (
            walls: [0.24, 0.22, 0.21, 0.22, 0.28, 0.44, 0.58],
            floor: [0.30, 0.36, 0.42, 0.46, 0.50, 0.52, 0.52],
            ceiling: [0.26, 0.23, 0.21, 0.22, 0.28, 0.44, 0.58]
        )
        let frequencies = Acoustics.Room.Bands.frequencies
        let eyring = frequencies.indices.map { band in
            let mean = (walls * absorptions.walls[band] + flat * absorptions.floor[band] + flat * absorptions.ceiling[band]) / area
            let m = room.air.attenuation(at: frequencies[band]) * log(10) / 10
            return 24 * log(10) * volume / (speed * (-area * log(1 - mean) + 4 * m * volume))
        }
        for band in frequencies.indices {
            #expect(abs(room.eyring.values[band] / eyring[band] - 1) < 1e-12)
        }

        let width = 1.0 / 3
        let start = Int(0.1 * Tests.rate)
        var energies = [[Double]](repeating: [], count: frequencies.count)
        for seed in [0, 1, 2, 3] {
            var generator = Tests.Seeded(state: UInt64(seed))
            let responses = room.responses(from: hall.source, to: hall.microphones, every: Tests.interval, using: &generator)
            for each in responses {
                var summed = [Double](repeating: 0, count: each[0].count)
                for direction in each { for place in summed.indices where place >= Int(0.09 * Tests.rate) { summed[place] += direction[place] } }
                for (band, frequency) in frequencies.enumerated() {
                    let banded = try Tests.band(summed, around: frequency, width: width)
                    if energies[band].isEmpty { energies[band] = [Double](repeating: 0, count: banded.count) }
                    for place in banded.indices { energies[band][place] += banded[place] * banded[place] }
                }
            }
        }

        for (band, frequency) in frequencies.enumerated() {
            let measured = Tests.decay(energies[band].map { $0.squareRoot() }, from: start)
            // The tail's power under the filter: each band's share at each frequency, weighted by the filter's
            // power there, dying by that band's time.
            var weights = [Double](repeating: 0, count: frequencies.count)
            (1..<24_000).forEach { line in
                let f = Double(line)
                let octaves = abs(log2(f / frequency))
                guard octaves < width else { return }
                let filter = pow(cos(Double.pi / 2 * octaves / width), 4)
                for other in frequencies.indices {
                    var unit = [Double](repeating: 0, count: frequencies.count)
                    unit[other] = 1
                    weights[other] += filter * Acoustics.Room.Bands(unit).value(at: f)
                }
            }
            let mixed = (0..<Int(4 * Tests.rate)).map { place in
                let time = Double(place) * Tests.interval
                return zip(weights, eyring).reduce(0) { $0 + $1.0 * exp(-6 * log(10) * time / $1.1) }.squareRoot()
            }
            let model = Tests.decay(mixed, from: start)
            #expect(
                abs(measured / model - 1) < 0.05,
                "\(frequency) Hz: \(measured) s against \(model) s from Eyring's times (\(eyring[band]) s in this band)"
            )
        }
    }
}
