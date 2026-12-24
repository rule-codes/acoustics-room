public import Acoustics
internal import Numeric

extension Acoustics.Room {
    public struct Bands: Hashable, Sendable {
        public var values: [Double]

        public init(_ values: [Double]) {
            precondition(values.count == Self.frequencies.count, "A value for each of the seven octave bands")
            self.values = values
        }
    }
}

extension Acoustics.Room.Bands {
    public static let frequencies: [Double] = [125, 250, 500, 1_000, 2_000, 4_000, 8_000]

    static let tenfold = Double.math.log(10)
    static let nepers = Double.math.log(10) / 10

    static func logarithm(_ x: Double) -> Double { Double.math.log(x) }

    public init(repeating value: Double) {
        self.init([Double](repeating: value, count: Self.frequencies.count))
    }

    static func share(of band: Int, at frequency: Double) -> Double {
        let place = frequency <= Self.frequencies[0] ? 0 : Double.math.log(frequency / Self.frequencies[0]) / Double.math.log(2)
        let held = Swift.min(place, Double.math.log(Self.frequencies[Self.frequencies.endIndex.advanced(by: -1)] / Self.frequencies[0]) / Double.math.log(2))
        return Swift.max(0, 1 - (held - Double(band)).magnitude)
    }

    public func value(at frequency: Double) -> Double {
        var sum = 0.0
        for band in values.indices { sum += values[band] * Self.share(of: band, at: frequency) }
        return sum
    }

    static func kernel(taps: Int, lines: Int, late: Double, every interval: Double, shaped shape: (Double) -> Double) -> [Double] {
        var heights = [Double](repeating: 0, count: lines / 2 + 1)
        var kernel = [Double](repeating: 0, count: taps)
        fill(&kernel, heights: &heights, lines: lines, late: late, every: interval, shaped: shape)
        return kernel
    }

    static func fill(_ kernel: inout [Double], heights: inout [Double], lines: Int, late: Double, every interval: Double, shaped shape: (Double) -> Double) {
        let half = Double(kernel.endIndex - 1) / 2
        for line in 0...lines / 2 { heights[line] = shape(Double(line) / (Double(lines) * interval)) }
        for tap in kernel.indices {
            let place = Double(tap) - half - late
            guard place.magnitude < half + 1 else {
                kernel[tap] = 0
                continue
            }
            var sum = heights[0]
            let turn = 2 * Double.math.cos(2 * Double.pi * place / Double(lines))
            var before = 1.0
            var cosine = turn / 2
            var line = 1
            while line < lines / 2 {
                sum += 2 * heights[line] * cosine
                let next = turn * cosine - before
                before = cosine
                cosine = next
                line += 1
            }
            sum += heights[lines / 2] * Double.math.cos(Double.pi * place)
            kernel[tap] = sum / Double(lines) * (1 + Double.math.cos(Double.pi * place / (half + 1))) / 2
        }
    }
}
