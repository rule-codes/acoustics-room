internal import Acoustics
internal import Numeric
internal import Vector

extension Acoustics.Room {
    /// A rule for the mean over the sphere: Gauss–Legendre in the upward part of the direction and an even
    /// spread around it. Its weights sum to one.
    enum Sphere {}
}

extension Acoustics.Room.Sphere {
    static let order = 48

    static func points(_ order: Int) -> [(way: Vector<3, Double>, weight: Double)] {
        var points: [(way: Vector<3, Double>, weight: Double)] = []
        let around = 2 * order
        for (height, weight) in legendre(order) {
            let flat = (1 - height * height).squareRoot()
            (0..<around).forEach { step in
                let turn = 2 * Double.pi * (Double(step) + 0.5) / Double(around)
                points.append((Vector(x: flat * Double.math.cos(turn), y: flat * Double.math.sin(turn), z: height), weight / 2 / Double(around)))
            }
        }
        return points
    }

    static func legendre(_ order: Int) -> [(node: Double, weight: Double)] {
        precondition(order >= 2)
        return (0..<order).map { index in
            var x = Double.math.cos(Double.pi * (Double(index) + 0.75) / (Double(order) + 0.5))
            var slope = 0.0
            for _ in 0..<100 {
                var p0 = 1.0
                var p1 = x
                (2...order).forEach { n in
                    let p2 = ((2 * Double(n) - 1) * x * p1 - (Double(n) - 1) * p0) / Double(n)
                    p0 = p1
                    p1 = p2
                }
                slope = Double(order) * (x * p1 - p0) / (x * x - 1)
                let step = p1 / slope
                x -= step
                if step.magnitude < 1e-15 { break }
            }
            return (x, 2 / ((1 - x * x) * slope * slope))
        }
    }
}
