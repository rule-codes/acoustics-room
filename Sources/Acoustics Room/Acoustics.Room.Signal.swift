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

    struct Signal: Hashable {
        let sound: Int
        let index: Int
    }
}
