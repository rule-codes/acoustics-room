public import Acoustics

extension Acoustics.Room {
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

extension Acoustics.Room.Sounding: Swift.Equatable {}
extension Acoustics.Room.Sounding: Swift.Hashable {}
