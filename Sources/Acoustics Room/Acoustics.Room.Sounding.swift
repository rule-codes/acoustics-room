public import Acoustics

extension Acoustics.Room {
    /// A source and what it sends: one signal for each of its directions, or one for all of them, in pascals one
    /// metre away.
    public struct Sounding: Sendable {
        public var source: Source
        public var signals: [[Double]]

        public init(_ source: Source, _ signals: [[Double]]) {
            precondition(
                signals.count == 1 || signals.count == source.directivity.directions.count,
                "One signal for each of the source's directions, or one for all"
            )
            self.source = source
            self.signals = signals
        }
    }
}
