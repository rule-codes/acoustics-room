#if (os(macOS) || os(Linux)) && !DEBUG
    import Acoustics_Room
    import Benchmark
    import Point
    import Testing

    extension Allocations {
        @Test
        func `Bands keep their seven values in one array`() {
            let room = Acoustics.Room.parlour
            Self.record("Acoustics.Room.Bands.init(repeating:)", expected: 1) { Benchmark.consume(Acoustics.Room.Bands(repeating: 0.5)) }
            Self.record("Acoustics.Room.absorbing", expected: 1) { Benchmark.consume(room.absorbing) }
            Self.record("Acoustics.Room.sabine", expected: 1) { Benchmark.consume(room.sabine) }
            Self.record("Acoustics.Room.eyring", expected: 1) { Benchmark.consume(room.eyring) }
        }

        @Test
        func `A room keeps its near and far surfaces in two arrays`() {
            Self.record("Acoustics.Room.chamber", expected: 2) { Benchmark.consume(Acoustics.Room.chamber) }
            Self.record("Acoustics.Room.parlour", expected: 2) { Benchmark.consume(Acoustics.Room.parlour) }
        }

        @Test
        func `Values built from arrays the caller holds keep those arrays`() {
            let values = [Double](repeating: 0.5, count: 7)
            let bands = Acoustics.Room.Bands(values)
            let surfaces = [bands, bands, bands]
            let room = Acoustics.Room.parlour
            let directions = room.size
            let ways = [directions]
            let gains = [bands]
            Self.record("Acoustics.Room.Bands.init(_:)", expected: 0) { Benchmark.consume(Acoustics.Room.Bands(values)) }
            Self.record("Acoustics.Room.Bands.value(at:)", expected: 0) { Benchmark.consume(bands.value(at: 1_000)) }
            Self.record("Acoustics.Room.Directivity.init(directions:gains:)", expected: 0) {
                Benchmark.consume(Acoustics.Room.Directivity(directions: ways, gains: gains))
            }
            Self.record("Acoustics.Room.init(size:near:far:air:noise:)", expected: 0) {
                Benchmark.consume(Acoustics.Room(size: room.size, near: surfaces, far: surfaces, air: room.air))
            }
            Self.record("Acoustics.Room.init(size:walls:floor:ceiling:air:noise:)", expected: 2) {
                Benchmark.consume(Acoustics.Room(size: room.size, walls: bands, floor: bands, ceiling: bands, air: room.air))
            }
        }

        @Test
        func `A source's directions share one set of even gains`() {
            let ways = [Acoustics.Room.parlour.size, Acoustics.Room.chamber.size]
            Self.record("Acoustics.Room.Directivity.init(toward:)", expected: 2) {
                Benchmark.consume(Acoustics.Room.Directivity(toward: ways))
            }
        }

        @Test
        func `An arrival keeps its gains in one array, the list of arrivals in another`() {
            let room = Acoustics.Room.parlour
            let source = Acoustics.Room.Source(at: Point(x: 1, y: 1, z: 1))
            let microphone = Acoustics.Room.Microphone(at: Point(x: 2, y: 2, z: 1.5))
            Self.record("Acoustics.Room.arrivals(from:to:within:)", expected: 2) {
                Benchmark.consume(room.arrivals(from: source, to: microphone, within: 0.005))
            }
        }

        @Test
        func `Responses keep their arrays and a fixed set of work buffers`() {
            let room = Acoustics.Room.chamber
            let point = Point<3, Double>(x: 1.5, y: 1.5, z: 1.5)
            let source = Acoustics.Room.Source(at: point)
            let microphones = [Acoustics.Room.Microphone(at: point)]
            var generator = SystemRandomNumberGenerator()
            // CEILING: The response arrays, the reverberation times, the factors, and the buffers each arrival and band refill.
            Self.record("Acoustics.Room.responses(from:to:every:mixing:using:)", expected: 17) {
                Benchmark.consume(room.responses(from: source, to: microphones, every: 1.5, using: &generator))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Hearing sounds keeps one array for each microphone beside its transforms`() async {
            let room = Acoustics.Room.chamber
            let point = Point<3, Double>(x: 1.5, y: 1.5, z: 1.5)
            let source = Acoustics.Room.Source(at: point)
            let microphones = [Acoustics.Room.Microphone(at: point)]
            let signals = [[1.5]]
            let sounds = [Acoustics.Room.Sounding(source, signals)]
            var generator = SystemRandomNumberGenerator()
            // CEILING: The responses, the Fourier transform and its spectra, and the tasks that make them.
            await Self.record("Acoustics.Room.heard(_:by:every:mixing:using:)", expected: 57) {
                Benchmark.consume(await room.heard(sounds, by: microphones, every: 1.5, using: &generator))
            }
            await Self.record("Acoustics.Room.heard(_:from:by:every:mixing:using:)", expected: 58) {
                Benchmark.consume(await room.heard(signals, from: source, by: microphones, every: 1.5, using: &generator))
            }
        }
    }
#endif
