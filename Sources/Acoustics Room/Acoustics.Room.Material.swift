public import Acoustics

extension Acoustics.Room {
    /// Published absorption coefficients of surfaces, 125 Hz to 8 kHz, from the annex of M. Vorländer,
    /// *Auralization* (Springer, 1st edition, 2008), as transcribed in pyroomacoustics'
    /// `pyroomacoustics/data/materials.json` (commit eb399899). Each name keeps the table's wording. Where the
    /// transcription stops at 4 kHz the 4 kHz value is held at 8 kHz; that value is this package's, not the
    /// table's. The original annex was not read; many of the transcription's 8 kHz values repeat its 4 kHz ones.
    public enum Material {}
}

extension Acoustics.Room.Material {
    /// "Walls, hard surfaces average (brick walls, plaster, hard floors, etc.)"
    public static let hard = Acoustics.Room.Bands([0.02, 0.02, 0.03, 0.03, 0.04, 0.05, 0.05])
    /// "Walls, rendered brickwork"
    public static let brickwork = Acoustics.Room.Bands([0.01, 0.02, 0.02, 0.03, 0.03, 0.04, 0.04])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Rough concrete"
    public static let roughConcrete = Acoustics.Room.Bands([0.02, 0.03, 0.03, 0.03, 0.04, 0.07, 0.07])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Smooth unpainted concrete"
    public static let smoothConcrete = Acoustics.Room.Bands([0.01, 0.01, 0.02, 0.02, 0.02, 0.05, 0.05])
    /// "Limestone walls"
    public static let limestone = Acoustics.Room.Bands([0.02, 0.02, 0.03, 0.04, 0.05, 0.05, 0.05])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Concrete floor"
    public static let concreteFloor = Acoustics.Room.Bands([0.01, 0.03, 0.05, 0.02, 0.02, 0.02, 0.02])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Marble floor"
    public static let marbleFloor = Acoustics.Room.Bands([0.01, 0.01, 0.01, 0.02, 0.02, 0.02, 0.02])
    /// "2 * 13 mm plasterboard on steel frame, 50 mm mineral wool in cavity, surface painted"
    public static let plasterboard = Acoustics.Room.Bands([0.15, 0.10, 0.06, 0.04, 0.04, 0.05, 0.05])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Wooden lining, 12 mm fixed on frame"
    public static let woodenLining = Acoustics.Room.Bands([0.27, 0.23, 0.22, 0.15, 0.10, 0.07, 0.06])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "16 mm wood on 40 mm studs"
    public static let woodOnStuds = Acoustics.Room.Bands([0.18, 0.12, 0.10, 0.09, 0.08, 0.07, 0.07])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Wood, stage floor, 2 layers, 27 mm over airspace" (8 kHz held)
    public static let stageFloor = Acoustics.Room.Bands([0.10, 0.07, 0.06, 0.06, 0.06, 0.06, 0.06])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Solid wooden door"
    public static let woodenDoor = Acoustics.Room.Bands([0.14, 0.10, 0.06, 0.08, 0.10, 0.10, 0.10])
    /// "Glass window, 0.68 kg/m2"
    public static let window = Acoustics.Room.Bands([0.10, 0.05, 0.04, 0.03, 0.03, 0.03, 0.03])
    /// "9 mm tufted pile carpet on felt underlay"
    public static let carpet = Acoustics.Room.Bands([0.08, 0.08, 0.30, 0.60, 0.75, 0.80, 0.80])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Tight velvet curtains"
    public static let velvetCurtains = Acoustics.Room.Bands([0.05, 0.12, 0.35, 0.45, 0.38, 0.36, 0.36])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Cotton curtains (0.5 kg/m2) draped to 3/4 area approx. 130 mm from wall"
    public static let cottonCurtains = Acoustics.Room.Bands([0.30, 0.45, 0.65, 0.56, 0.59, 0.71, 0.71])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Empty chairs, upholstered with cloth cover"
    public static let emptyChairs = Acoustics.Room.Bands([0.44, 0.60, 0.77, 0.89, 0.82, 0.70, 0.70])
    /// "Areas with audience, orchestra or choir including narrow aisles"
    public static let audience = Acoustics.Room.Bands([0.60, 0.74, 0.88, 0.96, 0.93, 0.85, 0.85])
    /// "Orchestra with instruments on podium, 1.5 m2 per person"
    public static let orchestra = Acoustics.Room.Bands([0.27, 0.53, 0.67, 0.93, 0.87, 0.80, 0.80])
    /// "Rockwool thickness = 50 mm, 80 kg/m3"
    public static let rockwool = Acoustics.Room.Bands([0.22, 0.60, 0.92, 0.90, 0.88, 0.88, 0.88])
    // swift-linter:disable:next compound identifier
    // REASON: two words of the table's wording; a namespace to group them would be a fourth name level.
    /// "Reverberation chamber walls"
    public static let reverberationChamber = Acoustics.Room.Bands([0.01, 0.01, 0.01, 0.02, 0.02, 0.04, 0.04])
}
