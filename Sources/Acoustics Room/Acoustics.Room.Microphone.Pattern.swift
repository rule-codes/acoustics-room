public import Acoustics

extension Acoustics.Room.Microphone {
    public enum Pattern {}
}

extension Acoustics.Room.Microphone.Pattern {
    public static let omni = 1.0
    public static let cardioid = 0.5
    public static let hypercardioid = 0.25
    public static let supercardioid = (3.0.squareRoot() - 1) / 2
    public static let eight = 0.0
}
