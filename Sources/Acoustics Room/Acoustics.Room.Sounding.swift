public import Acoustics

extension Acoustics.Room {
    public struct Sounding: Sendable {
        public let source: Source
        public let signals: [[Double]]

        public init(_ source: Source, _ signals: [[Double]]) throws(Error) {
            guard signals.count == 1 || signals.count == source.directivity.ways.count else { throw .signals }
            self.source = source
            self.signals = signals
        }
    }
}

extension Acoustics.Room.Sounding: Swift.Equatable {}
extension Acoustics.Room.Sounding: Swift.Hashable {}
