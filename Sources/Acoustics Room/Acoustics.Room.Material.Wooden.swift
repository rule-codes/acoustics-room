public import Acoustics

extension Acoustics.Room.Material {
    public enum Wooden {}
}

extension Acoustics.Room.Material.Wooden {
    public static let lining = Acoustics.Room.Bands([0.27, 0.23, 0.22, 0.15, 0.10, 0.07, 0.06])
    public static let door = Acoustics.Room.Bands([0.14, 0.10, 0.06, 0.08, 0.10, 0.10, 0.10])
}
