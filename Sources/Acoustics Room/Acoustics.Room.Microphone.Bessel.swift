internal import Acoustics
internal import Numeric

extension Acoustics.Room.Microphone {
    /// j₀(x), j₁(x) / x and j₂(x), by their series below x = 0.5 and in closed form above.
    struct Bessel {
        let zero: Double
        let oneOverX: Double
        let two: Double

        init(_ x: Double) {
            let x2 = x * x
            if x < 0.5 {
                zero = 1 - x2 / 6 * (1 - x2 / 20 * (1 - x2 / 42 * (1 - x2 / 72)))
                oneOverX = (1 - x2 / 10 * (1 - x2 / 28 * (1 - x2 / 54 * (1 - x2 / 88)))) / 3
                two = x2 / 15 * (1 - x2 / 14 * (1 - x2 / 36 * (1 - x2 / 66)))
            } else {
                let sine = Double.math.sin(x)
                let cosine = Double.math.cos(x)
                zero = sine / x
                oneOverX = (sine / x - cosine) / x2
                two = (3 / x2 - 1) * sine / x - 3 * cosine / x2
            }
        }
    }
}
