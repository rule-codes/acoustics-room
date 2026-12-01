public import Acoustics
public import Vector

extension Acoustics.Room {
    /// One way the sound goes from a source to a microphone: from a mirror image of the source, after
    /// `reflections` surfaces, `delay` seconds, leaving the source by its `direction`, arriving from `from` (a
    /// unit direction from the microphone toward the image), with `gains` per band: 1 / distance, √(1 − absorption)
    /// for each surface met, the air over the path, the source's gain that way and the microphone's from there.
    public struct Arrival: Hashable, Sendable {
        public var delay: Double
        public var distance: Double
        public var reflections: Int
        public var direction: Int
        public var from: Vector<3, Double>
        public var gains: Bands
    }
}
