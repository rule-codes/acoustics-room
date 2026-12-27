internal import Acoustics
internal import Numeric

extension Acoustics.Room {
    struct Spectrum {
        var zero: Double
        var between: [Double]
        var highest: Double
    }
}

extension Acoustics.Room.Spectrum {
    static var coarse: Self { Self(zero: 0, between: [Double](repeating: 0, count: 255), highest: 0) }
    static var fine: Self { Self(zero: 0, between: [Double](repeating: 0, count: 1_023), highest: 0) }

    var lines: Double { 2 * (Double(between.count) + 1) }

    mutating func shape(every interval: Double, _ height: (_ frequency: Double) -> Double) {
        let span = lines * interval
        zero = height(0 / span)
        for line in between.indices { between[line] = height((Double(line) + 1) / span) }
        highest = height(lines / 2 / span)
    }

    mutating func scale(by other: Self) {
        zero *= other.zero
        between.merge(other.between) { $0 *= $1 }
        highest *= other.highest
    }

    mutating func subtract(_ one: Self, times other: Self) {
        zero -= one.zero * other.zero
        between.merge(zip(one.between, other.between)) { $0 -= $1.0 * $1.1 }
        highest -= one.highest * other.highest
    }

    mutating func divide(by pivot: Self) {
        zero = Self.quotient(zero, pivot.zero)
        between.merge(pivot.between) { $0 = Self.quotient($0, $1) }
        highest = Self.quotient(highest, pivot.highest)
    }

    mutating func root() {
        zero = Swift.max(zero, 0).squareRoot()
        for line in between.indices { between[line] = Swift.max(between[line], 0).squareRoot() }
        highest = Swift.max(highest, 0).squareRoot()
    }

    private static func quotient(_ sum: Double, _ pivot: Double) -> Double { pivot > 1e-9 ? sum / pivot : 0 }

    func fill(_ kernel: inout [Double], scaled weight: Double, late: Double) {
        let half = Double(kernel.endIndex - 1) / 2
        for tap in kernel.indices {
            let place = Double(tap) - half - late
            var sum = zero
            let turn = 2 * Double.math.cos(2 * Double.pi * place / lines)
            var before = 1.0
            var cosine = turn / 2
            for height in between {
                sum += 2 * height * cosine
                let next = turn * cosine - before
                before = cosine
                cosine = next
            }
            sum += highest * Double.math.cos(Double.pi * place)
            kernel[tap] = sum / lines * (1 + Double.math.cos(Double.pi * place / (half + 1))) / 2 * weight
        }
    }
}
