public import Acoustics

extension Acoustics.Room.Material {
    public enum Concrete {}
}

extension Acoustics.Room.Material.Concrete {
    public static let rough = Acoustics.Room.Bands([0.02, 0.03, 0.03, 0.03, 0.04, 0.07, 0.07])
    public static let smooth = Acoustics.Room.Bands([0.01, 0.01, 0.02, 0.02, 0.02, 0.05, 0.05])
}
