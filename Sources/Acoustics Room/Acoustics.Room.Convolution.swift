internal import Acoustics
internal import Complex
internal import Fourier

extension Acoustics.Room {
    struct Convolution: Sendable {
        let size: Int
        let transform: Fourier.Transform<Double>

        init(holding count: Int) throws(Fourier.Error) {
            let size = 1 &<< (Int.bitWidth &- (count &- 1).leadingZeroBitCount)
            self.size = size
            self.transform = try Fourier.Transform<Double>(count: Cardinal(UInt(bitPattern: size)))
        }
    }
}

extension Acoustics.Room.Convolution {
    func spectrum(_ samples: [Double]) throws(Fourier.Error) -> [Complex.Number<Double>] {
        var padded = [Double](repeating: 0, count: Swift.max(size, 0))
        padded.merge(samples) { $0 = $1 }
        return try transform.forward(real: padded)
    }

    func signal(_ spectrum: [Complex.Number<Double>]) throws(Fourier.Error) -> [Double] {
        try transform.inverse(real: spectrum)
    }

    static func add(_ signal: [Complex.Number<Double>], through response: [Complex.Number<Double>], into sum: inout [Complex.Number<Double>]) {
        if sum.isEmpty {
            sum = zip(signal, response).map { $0 * $1 }
        } else {
            sum.merge(zip(signal, response)) { $0 += $1.0 * $1.1 }
        }
    }
}
