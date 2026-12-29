# acoustics-room

Use this package when computed sound should be heard the way a real pair of microphones in a real room hears it.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/acoustics-room", branch: "main")`
- `.product(name: "Acoustics Room", package: "acoustics-room")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Acoustics Room` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Acoustics_Room

- `Acoustics.Room` (struct)
- `Acoustics.Room.Arrival` (struct)
- `Acoustics.Room.Bands` (struct)
- `Acoustics.Room.Directivity` (struct)
- `Acoustics.Room.Directivity.Way` (struct)
- `Acoustics.Room.Error` (enum)
- `Acoustics.Room.Material` (enum)
- `Acoustics.Room.Material.Concrete` (enum)
- `Acoustics.Room.Material.Curtains` (enum)
- `Acoustics.Room.Material.Floor` (enum)
- `Acoustics.Room.Material.Wooden` (enum)
- `Acoustics.Room.Microphone` (struct)
- `Acoustics.Room.Microphone.Pattern` (enum)
- `Acoustics.Room.Sounding` (struct)
- `Acoustics.Room.Source` (struct)
