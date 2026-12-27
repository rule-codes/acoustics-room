import Acoustics
internal import Complex
internal import Fourier
import ISO_9613_1
internal import Numeric
internal import Point
internal import Standard_Library_Extensions
import Vector
internal import _Concurrency

extension Acoustics.Room {

    struct Path {
        let draw: Int
        let listener: Int
        let factor: Spectrum
        let everywhere: Double
        var kernel: [Double]
    }
}
