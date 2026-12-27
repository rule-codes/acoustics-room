public import Acoustics

extension Acoustics.Room {
    public enum Error: Swift.Error, Hashable, Sendable {
        case reach
        case length
        case signals
    }
}
