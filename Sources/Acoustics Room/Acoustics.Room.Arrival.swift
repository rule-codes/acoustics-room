public import Acoustics
public import Vector

extension Acoustics.Room {
    public struct Arrival: Hashable, Sendable {
        public var delay: Double
        public var distance: Double
        public var reflections: Int
        public var direction: Int
        public var from: Vector<3, Double>
        public var gains: Bands
    }
}
