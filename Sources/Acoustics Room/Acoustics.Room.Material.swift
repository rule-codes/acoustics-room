public import Acoustics

extension Acoustics.Room {
    public enum Material {}
}

extension Acoustics.Room.Material {
    public static let hard = Acoustics.Room.Bands([0.02, 0.02, 0.03, 0.03, 0.04, 0.05, 0.05])
    public static let brickwork = Acoustics.Room.Bands([0.01, 0.02, 0.02, 0.03, 0.03, 0.04, 0.04])
    public static let limestone = Acoustics.Room.Bands([0.02, 0.02, 0.03, 0.04, 0.05, 0.05, 0.05])
    public static let plasterboard = Acoustics.Room.Bands([0.15, 0.10, 0.06, 0.04, 0.04, 0.05, 0.05])
    public static let woodOnStuds = Acoustics.Room.Bands([0.18, 0.12, 0.10, 0.09, 0.08, 0.07, 0.07])
    public static let window = Acoustics.Room.Bands([0.10, 0.05, 0.04, 0.03, 0.03, 0.03, 0.03])
    public static let carpet = Acoustics.Room.Bands([0.08, 0.08, 0.30, 0.60, 0.75, 0.80, 0.80])
    public static let emptyChairs = Acoustics.Room.Bands([0.44, 0.60, 0.77, 0.89, 0.82, 0.70, 0.70])
    public static let audience = Acoustics.Room.Bands([0.60, 0.74, 0.88, 0.96, 0.93, 0.85, 0.85])
    public static let orchestra = Acoustics.Room.Bands([0.27, 0.53, 0.67, 0.93, 0.87, 0.80, 0.80])
    public static let rockwool = Acoustics.Room.Bands([0.22, 0.60, 0.92, 0.90, 0.88, 0.88, 0.88])
    public static let reverberationChamber = Acoustics.Room.Bands([0.01, 0.01, 0.01, 0.02, 0.02, 0.04, 0.04])
}
