public import Acoustics
public import Vector

extension Acoustics.Room {
    public struct Directivity: Hashable, Sendable {
        public var directions: [Vector<3, Double>]
        public var gains: [Bands]

        public init(directions: [Vector<3, Double>], gains: [Bands]) {
            precondition(directions.count == gains.count && !directions.isEmpty, "A gain for each direction, and at least one")
            self.directions = directions
            self.gains = gains
        }
    }
}

extension Acoustics.Room.Directivity {
    public init(toward directions: [Vector<3, Double>]) {
        let even = Acoustics.Room.Bands(repeating: 1)
        self.init(directions: directions, gains: directions.map { _ in even })
    }

    public static let omni = Self(toward: [Vector(x: 0, y: 0, z: 1)])
}
