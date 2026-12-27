public import Acoustics
public import Vector

extension Acoustics.Room.Directivity {
    public struct Way: Hashable, Sendable {
        public var direction: Vector<3, Double>
        public var gains: Acoustics.Room.Bands

        public init(_ direction: Vector<3, Double>, gains: Acoustics.Room.Bands) {
            self.direction = direction
            self.gains = gains
        }
    }
}
