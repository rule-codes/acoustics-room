import Acoustics_Room
import Testing

extension `Acoustics.Room Tests` {
    @Suite struct Rooms {}
}

extension `Acoustics.Room Tests`.Rooms {
    /// The chamber rings about as long as the music's old room, 1.2 s, in the middle of hearing, and the parlour
    /// about as long as the foley's, 0.7 s: the mean of Eyring's times at 500 Hz and 1 kHz, within 20%.
    @Test func `The chamber and the parlour ring about as long as the rooms they replace`() {
        func middle(_ room: Acoustics.Room) -> Double { (room.eyring.values[2] + room.eyring.values[3]) / 2 }
        #expect(abs(middle(.chamber) / 1.2 - 1) < 0.2, "chamber \(Acoustics.Room.chamber.eyring.values)")
        #expect(abs(middle(.parlour) / 0.7 - 1) < 0.2, "parlour \(Acoustics.Room.parlour.eyring.values)")
        #expect(Acoustics.Room.parlour.eyring.values[3] < Acoustics.Room.chamber.eyring.values[3])
    }
}
