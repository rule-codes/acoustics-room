public import Acoustics

extension Acoustics.Room.Material {
    public enum Floor {}
}

extension Acoustics.Room.Material.Floor {
    public static let concrete = Acoustics.Room.Bands([0.01, 0.03, 0.05, 0.02, 0.02, 0.02, 0.02])
    public static let marble = Acoustics.Room.Bands([0.01, 0.01, 0.01, 0.02, 0.02, 0.02, 0.02])
    public static let stage = Acoustics.Room.Bands([0.10, 0.07, 0.06, 0.06, 0.06, 0.06, 0.06])
}
