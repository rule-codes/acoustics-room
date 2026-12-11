public import Acoustics
internal import Numeric
public import Point
public import Vector

extension Acoustics.Room {
    public struct Microphone: Hashable, Sendable {
        public var position: Point<3, Double>
        public var axis: Vector<3, Double>
        public var round: Double

        public init(at position: Point<3, Double>, facing axis: Vector<3, Double> = Vector(x: 1, y: 0, z: 0), round: Double = Pattern.omni) {
            self.position = position
            self.axis = axis
            self.round = round
        }
    }
}

extension Acoustics.Room.Microphone {
    public func gain(from way: Vector<3, Double>) -> Double {
        round + (1 - round) * axis.dot(way)
    }

    public var everywhere: Double {
        (round * round + (1 - round) * (1 - round) / 3).squareRoot()
    }

    public static func pair(
        at center: Point<3, Double>,
        facing forward: Vector<3, Double>,
        up: Vector<3, Double> = Vector(x: 0, y: 0, z: 1),
        spacing: Double,
        angle: Double,
        round: Double
    ) -> [Self] {
        let right = Vector<3, Double>(
            x: forward[1] * up[2] - forward[2] * up[1],
            y: forward[2] * up[0] - forward[0] * up[2],
            z: forward[0] * up[1] - forward[1] * up[0]
        )
        let length = right.dot(right).squareRoot()
        let unit = Vector<3, Double>(x: right[0] / length, y: right[1] / length, z: right[2] / length)
        let along = Double.math.cos(angle / 2)
        let aside = Double.math.sin(angle / 2)
        func side(_ sign: Double) -> Self {
            Self(
                at: Point(x: center[0] + sign * unit[0] * spacing / 2, y: center[1] + sign * unit[1] * spacing / 2, z: center[2] + sign * unit[2] * spacing / 2),
                facing: Vector(x: along * forward[0] + sign * aside * unit[0], y: along * forward[1] + sign * aside * unit[1], z: along * forward[2] + sign * aside * unit[2]),
                round: round
            )
        }
        return [side(-1), side(1)]
    }

    public static func coherence(_ first: Self, _ second: Self, at frequency: Double, speed: Double) -> Double {
        let power = first.everywhere * second.everywhere
        guard power > 0 else { return 0 }
        let across = [second.position[0] - first.position[0], second.position[1] - first.position[1], second.position[2] - first.position[2]]
        let distance = (across[0] * across[0] + across[1] * across[1] + across[2] * across[2]).squareRoot()
        let x = 2 * Double.pi * frequency * distance / speed
        let bessel = Bessel(x)
        let line = distance > 0 ? Vector<3, Double>(x: across[0] / distance, y: across[1] / distance, z: across[2] / distance) : Vector(x: 0, y: 0, z: 0)
        let a = first.round
        let b = 1 - first.round
        let c = second.round
        let d = 1 - second.round
        let sum = a * c * bessel.zero + b * d * (first.axis.dot(second.axis) * bessel.oneOverX - first.axis.dot(line) * second.axis.dot(line) * bessel.two)
        return sum / power
    }
}
