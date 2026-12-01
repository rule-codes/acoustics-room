public import Acoustics
internal import Numeric
public import Point
public import Vector

extension Acoustics.Room {
    /// A place and a directivity. A source may have a `floor`, the lowest it sends sound, as the upward part of a
    /// unit direction: what would leave lower leaves at that height, times `shade`. A drum on its kettle is one.
    public struct Source: Hashable, Sendable {
        public var position: Point<3, Double>
        public var directivity: Directivity
        public var floor: Double
        public var shade: Double

        public init(at position: Point<3, Double>, radiating directivity: Directivity = .omni, above floor: Double = -1, shade: Double = 1) {
            self.position = position
            self.directivity = directivity
            self.floor = floor
            self.shade = shade
        }
    }
}

extension Acoustics.Room.Source {
    /// The direction a sound leaving along `way` is the sound of, and the shade it is under.
    public func nearest(to way: Vector<3, Double>) -> (direction: Int, gain: Double) {
        var seen = way
        var gain = 1.0
        if way[2] < floor {
            let flat = (way[0] * way[0] + way[1] * way[1]).squareRoot()
            let lifted = (1 - floor * floor).squareRoot()
            seen = flat > 0 ? Vector(x: way[0] / flat * lifted, y: way[1] / flat * lifted, z: floor) : Vector(x: 0, y: 0, z: 1)
            gain = shade
        }
        var best = 0
        var most = -Double.infinity
        for (index, direction) in directivity.directions.enumerated() {
            let along = direction.dot(seen)
            if along > most {
                most = along
                best = index
            }
        }
        return (best, gain)
    }

    /// The share of all directions each direction sends into, in power and with the shade: the mean over the
    /// sphere of the squared shade where it is the nearest. Without a floor they sum to one.
    public var shares: [Double] {
        var shares = [Double](repeating: 0, count: directivity.directions.count)
        for (way, weight) in Acoustics.Room.Sphere.points(Acoustics.Room.Sphere.order) {
            let chosen = nearest(to: way)
            shares[chosen.direction] += weight * chosen.gain * chosen.gain
        }
        return shares
    }
}
