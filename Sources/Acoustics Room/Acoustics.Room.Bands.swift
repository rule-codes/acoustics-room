public import Acoustics
internal import Numeric
internal import Vector

extension Acoustics.Room {
    public struct Bands: Hashable, Sendable {
        var vector: Vector<7, Double>

        public init(_ values: [7 of Double]) {
            vector = Vector(values)
        }
    }
}

extension Acoustics.Room.Bands {
    public static let frequencies: [7 of Double] = [125, 250, 500, 1_000, 2_000, 4_000, 8_000]

    static let tenfold = Double.math.log(10)
    static let nepers = Double.math.log(10) / 10

    static func logarithm(_ x: Double) -> Double { Double.math.log(x) }

    public init(repeating value: Double) {
        self.init([7 of Double](repeating: value))
    }

    public var values: [7 of Double] {
        get { vector.components }
        set { vector.components = newValue }
    }

    static func share(of band: Int, at frequency: Double) -> Double {
        let place = Swift.max(Double.math.log(frequency / Self.frequencies[0]) / Double.math.log(2), 0)
        let held = Swift.min(place, Double.math.log(Self.frequencies[6] / Self.frequencies[0]) / Double.math.log(2))
        return Swift.max(0, 1 - (held - Double(band)).magnitude)
    }

    public func value(at frequency: Double) -> Double {
        var sum = 0.0
        for band in values.indices { sum += values[band] * Self.share(of: band, at: frequency) }
        return sum
    }
}
