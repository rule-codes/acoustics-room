# acoustics-room

Use this package when computed sound should be heard the way a real pair of microphones in a real room hears it. `Acoustics.Room` is a box: published absorption for each of its six surfaces in seven octave bands, air by ISO 9613-1, and, if you give one, a noise floor. A `Source` sits at a place with a `Directivity`, one gain per band for each direction. Give `heard(_:by:every:mixing:using:)` every `Sounding` (a source and its signals) and the microphones, and it returns one signal for each microphone. Each source goes through its own computed room: early echoes from its mirror images, then a late tail for each microphone. No signal is mixed down to one shared mono bus. `responses(from:to:every:mixing:using:)` gives those responses, and `arrivals(from:to:within:)` gives the echoes one by one. Nothing recorded is used. Units: lengths in metres, times in seconds, frequencies in hertz. Signals are `Double` sound pressures in pascals, as heard one metre from the source.

## Laws

- `Bands` holds a value for each of 125, 250, 500, 1000, 2000, 4000 and 8000 Hz. Between two of these a value is drawn straight on the octave scale. Below the first band and above the last it stays at the end value. Together the bands share out every frequency whole.
- `Material` holds absorption coefficients from the annex of M. Vorländer, *Auralization* (Springer, 2008). They are as transcribed in pyroomacoustics' `data/materials.json` at commit `eb399899`; the annex itself was not read. Where the transcription stops at 4 kHz, this package holds that value at 8 kHz.
- `speed` is the speed of `Acoustics.Air.room` (343.2 m/s) × √(temperature / 293.15 K).
- `sabine` is 24 ln 10 × V / (c × (S ᾱ + 4mV)), and `eyring` is 24 ln 10 × V / (c × (−S ln(1 − ᾱ) + 4mV)).
  - V is the volume and S the surface area.
  - ᾱ is the absorption averaged over the surfaces, weighted by area.
  - m is the air's attenuation at the band's frequency, in nepers of power per metre.
  - As absorption vanishes the two agree, and Eyring's is always the shorter.
- An `Arrival` comes from one mirror image of the source.
  - Its `delay` is the image's distance to the microphone over the speed of sound.
  - Its gain per band is the product of:
    - 1 / distance (never more than 1 / 0.05 m);
    - √(1 − absorption) for each surface it met;
    - ISO 9613-1's attenuation over the path;
    - the source's gain in the direction it left;
    - the microphone's gain for the direction it came from.
  - The arrivals within a time are exactly the images of the lattice within that distance.
  - Their energy dies away as Eyring's time says.
- Up to the `mixing` time (80 ms unless given), each arrival becomes a zero-phase filter of 255 taps. Its delay keeps fractions of a sample.
- A `Source` sends sound in a direction through the nearest of its directions. A `floor` and a `shade` lift what would leave below a height, and weaken it; a drum on its kettle is such a source. `shares` gives each direction's part of the sphere, in power.
- A `Microphone` hears a sound from the unit direction u at A + (1 − A)(axis · u), where A is how `round` it is.
  - `Pattern` gives the usual values of A: omni 1, cardioid ½, figure-of-eight 0.
  - The hypercardioid, ¼, hears the least of a diffuse field relative to its axis, with a directivity factor of 4.
  - The supercardioid, (√3 − 1)/2, hears the least from behind relative to the front.
  - Of sound from everywhere, a microphone hears √(A² + (1 − A)²/3).
  - `pair(at:facing:up:spacing:angle:round:)` places two microphones symmetrically. The ORTF and NOS geometries are not given as presets, because their published values were not read.
- `Microphone.coherence` is how alike two microphones hear a diffuse field: ∫ g₁g₂ cos(k d·u) dΩ / √(∫g₁² ∫g₂²).
  - For first-order patterns it is exact in spherical Bessel functions.
  - For two omnis it is sin(kd)/(kd) (Cook et al., J. Acoust. Soc. Am. 27, 1072, 1955).
  - The out-of-phase part is left out. It is zero for any pair mirrored about the plane between its microphones.
- From the mixing time on, every band of every direction drives sparse pulses of either sign.
  - There are 2000 pulses a second, shared among the source's directions.
  - Each direction is weighted by its share of the sphere and its gain in the band.
  - The pulses start at the strength of the mirror images there would be: power at a rate of 4π × c / V.
  - They fall as Eyring's time says, until they are 70 dB down.
  - Between two band centres the tail is the sum of both bands' tails, each falling by its own time, so there it dies in two slopes, the slower one last.
- Every microphone hears independent draws through a lower-triangular factor L, where L Lᵀ is the microphones' coherence matrix at each frequency. So any number of microphones hear their tails as alike as the field makes them. Two microphones in one place hear the same.
- The generator gives the draws. The same draws give the same room.
- `noise` is a set of octave-band levels in dB re 20 µPa.
  - Its spectral density is the band's mean square over the band's width, f/√2, drawn in decibels between bands.
  - Each microphone hears it from everywhere, as alike between microphones as a diffuse field makes it.
- With several sources, the microphones hear exactly the sum of what each source would give alone, given the same draws in turn.
- The output is as long as the longest signal plus the longest response, less one sample. Convolution is by swift-fourier's transform.
