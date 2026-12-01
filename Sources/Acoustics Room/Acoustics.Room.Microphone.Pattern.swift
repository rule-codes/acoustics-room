public import Acoustics

extension Acoustics.Room.Microphone {
    /// The roundness of the named first-order patterns. Omni, cardioid and figure of eight are their definitions;
    /// the hypercardioid is the pattern that hears least of a diffuse field for what it hears on its axis, and
    /// the supercardioid the one that hears least from behind for what it hears in front, both derived here.
    public enum Pattern {}
}

extension Acoustics.Room.Microphone.Pattern {
    public static let omni = 1.0
    public static let cardioid = 0.5
    /// Maximises the directivity factor 1 / (A² + (1 − A)² / 3): A = 1/4, a factor of 4.
    public static let hypercardioid = 0.25
    /// Maximises the power heard from the front half over the back half: A = (√3 − 1) / 2.
    public static let supercardioid = (3.0.squareRoot() - 1) / 2
    public static let eight = 0.0
}
