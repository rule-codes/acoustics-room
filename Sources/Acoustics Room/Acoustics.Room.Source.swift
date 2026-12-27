public import Acoustics
internal import Numeric
public import Point
public import Vector

extension Acoustics.Room {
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
    public func nearest(to way: Vector<3, Double>) -> (direction: Int, gain: Double)? {
        leaving(way).map { ($0.direction, $0.gain) }
    }

    func leaving(_ way: Vector<3, Double>) -> (direction: Int, gain: Double, bands: Acoustics.Room.Bands)? {
        var seen = way
        var gain = 1.0
        if way[2] < floor {
            let flat = (way[0] * way[0] + way[1] * way[1]).squareRoot()
            let lifted = (1 - floor * floor).squareRoot()
            seen = flat > 0 ? Vector(x: way[0] / flat * lifted, y: way[1] / flat * lifted, z: floor) : Vector(x: 0, y: 0, z: 1)
            gain = shade
        }
        var best = directivity.ways.first.map { (direction: 0, gain: gain, bands: $0.gains) }
        var most = -Double.infinity
        for (index, way) in directivity.ways.enumerated() {
            let along = way.direction.dot(seen)
            if along > most {
                most = along
                best = (index, gain, way.gains)
            }
        }
        return best
    }

    public var shares: [Double] {
        var shares = [Double](repeating: 0, count: directivity.ways.count)
        Acoustics.Room.Sphere.points { way, weight in
            guard let chosen = nearest(to: way) else { return }
            shares[chosen.direction] += weight * chosen.gain * chosen.gain
        }
        return shares
    }
}
