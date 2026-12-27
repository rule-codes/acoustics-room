internal import Acoustics
internal import Numeric
internal import Vector

extension Acoustics.Room {
    enum Sphere {}
}

extension Acoustics.Room.Sphere {
    static var order: Int { 48 }
    static var around: Int { 96 }

    static func points(_ body: (_ way: Vector<3, Double>, _ weight: Double) -> Void) {
        for index in 0..<order {
            let (height, weight) = legendre(at: index)
            let flat = (1 - height * height).squareRoot()
            for step in 0..<around {
                let turn = 2 * Double.pi * (Double(step) + 0.5) / Double(around)
                body(Vector(x: flat * Double.math.cos(turn), y: flat * Double.math.sin(turn), z: height), weight / 2 / Double(around))
            }
        }
    }

    static func legendre(at index: Int) -> (node: Double, weight: Double) {
        var x = Double.math.cos(Double.pi * (Double(index) + 0.75) / (Double(order) + 0.5))
        var slope = 0.0
        for _ in 0..<100 {
            var p0 = 1.0
            var p1 = x
            for n in 2...order {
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
