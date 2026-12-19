public import Acoustics

extension Acoustics.Room.Material {
    public enum Curtains {}
}

extension Acoustics.Room.Material.Curtains {
    public static let velvet = Acoustics.Room.Bands([0.05, 0.12, 0.35, 0.45, 0.38, 0.36, 0.36])
    public static let cotton = Acoustics.Room.Bands([0.30, 0.45, 0.65, 0.56, 0.59, 0.71, 0.71])
}
