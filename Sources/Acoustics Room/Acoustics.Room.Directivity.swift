public import Acoustics
public import Vector

extension Acoustics.Room {
    public struct Directivity: Hashable, Sendable {
        public var ways: [Way]

        public init(_ ways: [Way]) {
            self.ways = ways
        }
    }
}

extension Acoustics.Room.Directivity {
    public init(toward directions: [Vector<3, Double>]) {
        self.init(directions.map { Way($0, gains: Acoustics.Room.Bands(repeating: 1)) })
    }

    public static let omni = Self(toward: [Vector(x: 0, y: 0, z: 1)])
}
