#if (os(macOS) || os(Linux)) && !DEBUG
    import Acoustics_Room
    import Benchmark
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
    }
#endif
