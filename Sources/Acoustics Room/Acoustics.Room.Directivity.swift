public import Acoustics
public import Vector

extension Acoustics.Room {
    /// How a source sends sound around it: unit directions in the room's axes, each with a gain per band. Sound
    /// that leaves in some direction is that of the nearest of them. An instrument supplies its own.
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
    /// Directions that each send their own signal as it is.
    public init(toward directions: [Vector<3, Double>]) {
        self.init(directions: directions, gains: directions.map { _ in Acoustics.Room.Bands(repeating: 1) })
    }

    /// The same sound every way.
    public static let omni = Self(toward: [Vector(x: 0, y: 0, z: 1)])
}
