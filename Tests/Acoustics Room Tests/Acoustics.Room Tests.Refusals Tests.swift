import Acoustics_Room
import Foundation
import Standard_Library_Extensions_Test_Support
import Testing

extension `Acoustics.Room Tests` {
    @Suite struct Refusals {}
    @Suite struct Silence {}
}

extension `Acoustics.Room Tests`.Refusals {
    static let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1))
    static let microphone = Acoustics.Room.Microphone(at: Point(x: 5, y: 3, z: 1))

    @Test(arguments: [Double.nan, .infinity, -1])
    func `A time that reaches no number of images is refused`(within: Double) {
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        #expect(throws: Acoustics.Room.Error.reach) { try room.arrivals(from: Self.source, to: Self.microphone, within: within) }
    }

    @Test(arguments: [Vector<3, Double>(x: 0, y: 7, z: 4), Vector(x: 9, y: -7, z: 4), Vector(x: 9, y: 7, z: .nan)])
    func `A room without a width, a depth or a height has no images`(size: Vector<3, Double>) {
        var room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        room.size = size
        #expect(throws: Acoustics.Room.Error.reach) { try room.arrivals(from: Self.source, to: Self.microphone, within: 0.05) }
    }

    @Test func `Air below absolute zero carries no sound`() {
        var room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        room.air.temperature = -1
        #expect(throws: Acoustics.Room.Error.reach) { try room.arrivals(from: Self.source, to: Self.microphone, within: 0.05) }
    }

    @Test(.hang, arguments: [0, Double.nan, -1.0 / 48_000, 1e-300])
    func `An interval that gives no number of samples is refused`(interval: Double) async {
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var generator = `Acoustics.Room Tests`.Seeded(state: 1)
        #expect(throws: Acoustics.Room.Error.length) { try room.responses(from: Self.source, to: [Self.microphone], every: interval, using: &generator) }
        await #expect(throws: Acoustics.Room.Error.length) { try await room.heard([[1]], from: Self.source, by: [Self.microphone], every: interval, using: &generator) }
    }

    @Test(.hang) func `Signals that are neither one for all ways nor one for each are refused`() async {
        let two = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: [`Acoustics.Room Tests`.up, Vector(x: 1, y: 0, z: 0)]))
        #expect(throws: Acoustics.Room.Error.signals) { try Acoustics.Room.Sounding(two, []) }
        #expect(throws: Acoustics.Room.Error.signals) { try Acoustics.Room.Sounding(two, [[1], [1], [1]]) }
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var generator = `Acoustics.Room Tests`.Seeded(state: 1)
        await #expect(throws: Acoustics.Room.Error.signals) {
            try await room.heard([[1], [1]], from: Self.source, by: [Self.microphone], every: `Acoustics.Room Tests`.interval, using: &generator)
        }
    }
}

extension `Acoustics.Room Tests`.Silence {
    typealias Refusals = `Acoustics.Room Tests`.Refusals
    static let dumb = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init([]))
    static let interval = `Acoustics.Room Tests`.interval

    static func heard(_ sounds: [Acoustics.Room.Sounding], noise: Acoustics.Room.Bands? = nil) async throws -> [[Double]] {
        var generator = `Acoustics.Room Tests`.Seeded(state: 6)
        return try await `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5, noise: noise)
            .heard(sounds, by: [Refusals.microphone, Refusals.microphone], every: interval, using: &generator)
    }

    @Test func `A source that radiates in no direction is not heard`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var generator = `Acoustics.Room Tests`.Seeded(state: 6)
        #expect(Self.dumb.nearest(to: `Acoustics.Room Tests`.up) == nil)
        #expect(Self.dumb.shares.isEmpty)
        #expect(try room.arrivals(from: Self.dumb, to: Refusals.microphone, within: 0.05).isEmpty)
        #expect(try room.responses(from: Self.dumb, to: [Refusals.microphone], every: Self.interval, using: &generator) == [[]])
    }

    @Test(.hang) func `A silent source beside another changes nothing of it`() async throws {
        let sound = try Acoustics.Room.Sounding(Refusals.source, [[1, 0.5]])
        let alone = try await Self.heard([sound])
        let beside = try await Self.heard([.init(Self.dumb, [[1]]), .init(Self.dumb, []), sound])
        #expect(alone[0].contains { abs($0) > 0.1 })
        #expect(beside == alone)
        #expect(try await Self.heard([sound, .init(Refusals.source, [[]])]) == alone)
    }

    @Test(.hang) func `With nothing to hear, each microphone hears no sample, noise or not`() async throws {
        for noise in [nil, Acoustics.Room.Bands(repeating: 40)] {
            #expect(try await Self.heard([], noise: noise) == [[], []])
            #expect(try await Self.heard([.init(Refusals.source, [[]])], noise: noise) == [[], []])
            #expect(try await Self.heard([.init(Self.dumb, [[1, 2]])], noise: noise) == [[], []])
        }
    }

    @Test(.hang) func `Without microphones there is nothing to answer`() async throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var generator = `Acoustics.Room Tests`.Seeded(state: 6)
        #expect(try room.responses(from: Refusals.source, to: [], every: Self.interval, using: &generator).isEmpty)
        #expect(try await room.heard([[1]], from: Refusals.source, by: [], every: Self.interval, using: &generator).isEmpty)
        #expect(generator.state == 6)
    }

    @Test func `A way whose gains are nought sends nothing, early or late`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var generator = `Acoustics.Room Tests`.Seeded(state: 6)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init([.init(`Acoustics.Room Tests`.up, gains: .init(repeating: 0))]))
        let responses = try room.responses(from: source, to: [Refusals.microphone], every: Self.interval, using: &generator)
        #expect(responses[0][0].allSatisfy { $0 == 0 })
        #expect(!responses[0][0].isEmpty)
    }
}

extension `Acoustics.Room Tests`.Directivity {
    @Test func `What would leave through the floor leaves along it, and straight down goes up`() throws {
        let ways: [Vector<3, Double>] = [Vector(x: 1, y: 0, z: 0), Vector(x: 0, y: 1, z: 0), Vector(x: 0, y: 0, z: 1)]
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: ways), above: 0, shade: 0.5)
        let along = try #require(source.nearest(to: Vector(x: 0.1, y: 0, z: -0.9)))
        #expect(along.direction == 0 && along.gain == 0.5)
        let aside = try #require(source.nearest(to: Vector(x: 0, y: 0.1, z: -0.9)))
        #expect(aside.direction == 1 && aside.gain == 0.5)
        let down = try #require(source.nearest(to: Vector(x: 0, y: 0, z: -1)))
        #expect(down.direction == 2 && down.gain == 0.5)
        let level = try #require(source.nearest(to: Vector(x: 1, y: 0, z: 0)))
        #expect(level.direction == 0 && level.gain == 1)
    }

    @Test func `Of two ways as near, the first is taken`() throws {
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: [Vector(x: 1, y: 0, z: 0), Vector(x: 1, y: 0, z: 0)]))
        #expect(try #require(source.nearest(to: Vector(x: 1, y: 0, z: 0))).direction == 0)
    }

    @Test func `What a surface sends back left the source towards that surface`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.1, floor: 0.1, ceiling: 0.1)
        let ways: [Vector<3, Double>] = [
            Vector(x: -1, y: 0, z: 0), Vector(x: 1, y: 0, z: 0), Vector(x: 0, y: -1, z: 0), Vector(x: 0, y: 1, z: 0), Vector(x: 0, y: 0, z: -1), Vector(x: 0, y: 0, z: 1),
        ]
        let source = Acoustics.Room.Source(at: Point(x: 4.4, y: 3.4, z: 2), radiating: .init(toward: ways))
        let once = try room.arrivals(from: source, to: .init(at: Point(x: 4.5, y: 3.5, z: 2.1)), within: 0.05).filter { $0.reflections == 1 }
        #expect(once.count == 6)
        for arrival in once {
            let reflected = try #require(ways.indices.max { ways[$0].dot(arrival.from) < ways[$1].dot(arrival.from) })
            #expect(arrival.direction == reflected)
        }
    }

    @Test(.hang) func `One signal for all ways is that signal for each of them`() async throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.8, floor: 0.8, ceiling: 0.8)
        let source = Acoustics.Room.Source(at: Point(x: 2, y: 3, z: 1), radiating: .init(toward: [`Acoustics.Room Tests`.up, Vector(x: 0, y: 0, z: -1)]))
        let microphones = [Acoustics.Room.Microphone(at: Point(x: 5, y: 3, z: 2))]
        var one = `Acoustics.Room Tests`.Seeded(state: 1)
        var each = one
        let all = try await room.heard([[1, 0.5]], from: source, by: microphones, every: `Acoustics.Room Tests`.interval, using: &one)[0]
        let split = try await room.heard([[1, 0.5], [1, 0.5]], from: source, by: microphones, every: `Acoustics.Room Tests`.interval, using: &each)[0]
        #expect(all.count == split.count)
        #expect(zip(all, split).allSatisfy { abs($0 - $1) < 1e-12 })
    }
}

extension `Acoustics.Room Tests`.Bands {
    @Test func `One band changes and leaves the others`() {
        var bands = Acoustics.Room.Bands(repeating: 1)
        bands.values[2] = 3
        #expect(bands == Acoustics.Room.Bands([1, 1, 3, 1, 1, 1, 1]))
    }
}

extension `Acoustics.Room Tests`.Early {
    @Test func `An image as far as the sound reaches is still an arrival`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.1, floor: 0.1, ceiling: 0.1)
        let reach = room.speed * 0.01
        let arrivals = try room.arrivals(from: .init(at: Point(x: 0, y: 0, z: 0)), to: .init(at: Point(x: reach, y: 0, z: 0)), within: 0.01)
        #expect(arrivals.count == 8)
        #expect(arrivals.allSatisfy { $0.distance == reach })
    }

    @Test func `Nearer than five centimetres a source grows no louder`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 1, floor: 1, ceiling: 1)
        let place = Point<3, Double>(x: 2, y: 3, z: 1)
        let direct = try #require(try room.arrivals(from: .init(at: place), to: .init(at: place), within: 0.001).first)
        #expect(direct.distance == 0 && direct.delay == 0)
        #expect(abs(direct.gains.values[0] - 20) < 0.001)
    }

    @Test func `Each surface takes its own share at each bounce`() throws {
        func bands(_ value: Double) -> Acoustics.Room.Bands { Acoustics.Room.Bands(repeating: value) }
        let near = Vector<3, Acoustics.Room.Bands>(x: bands(0.1), y: bands(0.2), z: bands(0.3))
        let far = Vector<3, Acoustics.Room.Bands>(x: bands(0.4), y: bands(0.5), z: bands(0.6))
        let room = Acoustics.Room(size: Vector(x: 9, y: 7, z: 4), near: near, far: far, air: `Acoustics.Room Tests`.air)
        let arrivals = try room.arrivals(from: .init(at: Point(x: 4, y: 3, z: 1.5)), to: .init(at: Point(x: 4, y: 3, z: 1.5)), within: 0.06)
        let fading = room.air.attenuation(at: 125)
        let bounced: [(Double, Double)] = [(8, 0.9), (10, 0.6), (6, 0.8), (3, 0.7), (5, 0.4), (18, 0.54), (14, 0.4)]
        for (distance, left) in bounced {
            let met = arrivals.filter { abs($0.distance - distance) < 1e-9 }.map { $0.gains.values[0] }
            let air: Double = pow(10, -fading * distance / 20)
            let expected: Double = left.squareRoot() / distance * air
            #expect(met.contains { abs($0 - expected) < 1e-12 }, "\(distance) m")
        }
    }
}

extension `Acoustics.Room Tests`.Late {
    struct Alternating: RandomNumberGenerator {
        var draws: (UInt64, UInt64)

        mutating func next() -> UInt64 {
            draws = (draws.1, draws.0)
            return draws.1
        }
    }

    @Test func `A coin of a half falls as one above a half, and one below falls the other way`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.8, floor: 0.8, ceiling: 0.8)
        func tail(_ coin: UInt64) throws -> [Double] {
            var generator = Alternating(draws: (1 << 62, coin))
            return try room.responses(
                from: .init(at: Point(x: 2, y: 3, z: 1)),
                to: [.init(at: Point(x: 5, y: 3, z: 1))],
                every: `Acoustics.Room Tests`.interval,
                mixing: 0,
                using: &generator
            )[0][0]
        }
        let half = try tail(1 << 63)
        #expect(try half == tail(3 << 62))
        #expect(try half == tail(1 << 61).map { -$0 })
        #expect(half.reduce(0, +) > 0)
    }

    @Test func `The tail is loudest where it starts`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.8, floor: 0.8, ceiling: 0.8)
        var generator = `Acoustics.Room Tests`.Seeded(state: 3)
        let tail = try room.responses(
            from: .init(at: Point(x: 2, y: 3, z: 1)),
            to: [.init(at: Point(x: 5, y: 3, z: 1))],
            every: `Acoustics.Room Tests`.interval,
            mixing: 0,
            using: &generator
        )[0][0]
        func energy(_ places: Range<Int>) -> Double { tail[places].reduce(0) { $0 + $1 * $1 } }
        #expect(energy(0..<200) > energy(400..<600))
        #expect(energy(400..<600) > energy(1_600..<1_800))
    }

    @Test func `A third microphone is as alike to the second as a diffuse field makes it`() throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.05, floor: 0.05, ceiling: 0.05)
        let row = [4.0, 4.1, 4.2].map { Acoustics.Room.Microphone(at: Point(x: 6, y: $0, z: 1.5)) }
        let frequencies = [600.0, 800, 1_000, 1_300]
        let rise = 6.908 / room.eyring.values[3]
        var second: [Double] = []
        var third: [Double] = []
        for seed in [0, 1, 2] {
            var generator = `Acoustics.Room Tests`.Seeded(state: UInt64(seed))
            let responses = try room.responses(from: .init(at: Point(x: 2, y: 3, z: 1)), to: row, every: `Acoustics.Room Tests`.interval, using: &generator)
            for place in Int(0.1 * 48_000)..<Int(2.5 * 48_000) {
                let lift = exp(rise * Double(place) / 48_000)
                second.append(responses[1][0][place] * lift)
                third.append(responses[2][0][place] * lift)
            }
        }
        for (frequency, value) in zip(frequencies, try `Acoustics.Room Tests`.coherence(second, third, at: frequencies)) {
            let expected = Acoustics.Room.Microphone.coherence(row[1], row[2], at: frequency, speed: room.speed)
            #expect(abs(value - expected) < 0.08, "\(frequency) Hz: \(value) against \(expected)")
        }
    }
}

extension `Acoustics.Room Tests`.Noise {
    @Test(.hang) func `With nothing to hear, no noise is drawn`() async throws {
        let noisy = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5, noise: .init(repeating: 40))
        let still = `Acoustics.Room Tests`.box(walls: 0.5, floor: 0.5, ceiling: 0.5)
        var one = `Acoustics.Room Tests`.Seeded(state: 1)
        var other = one
        let source = `Acoustics.Room Tests`.Refusals.source
        let microphones = [`Acoustics.Room Tests`.Refusals.microphone]
        _ = try await noisy.heard([[]], from: source, by: microphones, every: `Acoustics.Room Tests`.interval, using: &one)
        _ = try await still.heard([[]], from: source, by: microphones, every: `Acoustics.Room Tests`.interval, using: &other)
        #expect(one.state == other.state)
    }

    @Test(.hang) func `The room's noise has less at nought hertz than just above it`() async throws {
        let room = `Acoustics.Room Tests`.box(walls: 0.8, floor: 0.8, ceiling: 0.8, noise: .init(repeating: 40))
        var generator = `Acoustics.Room Tests`.Seeded(state: 2)
        let heard = try await room.heard(
            [[Double](repeating: 0, count: 480_000)],
            from: `Acoustics.Room Tests`.Refusals.source,
            by: [`Acoustics.Room Tests`.Refusals.microphone],
            every: `Acoustics.Room Tests`.interval,
            using: &generator
        )[0]
        let block = 2_400
        let means = stride(from: 0, to: 480_000, by: block).map { heard[$0..<($0 + block)].reduce(0, +) / Double(block) }
        let measured = means.reduce(0) { $0 + $1 * $1 } / Double(means.count)
        let density: Double = 4e-6 / (125 / 2.0.squareRoot())
        let flat: Double = density / 2 / (Double(block) / 48_000)
        #expect(measured / flat < 0.8, "\(measured / flat)")
        #expect(measured / flat > 0.3, "\(measured / flat)")
    }
}
