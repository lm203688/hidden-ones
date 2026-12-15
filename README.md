# Hidden Ones — shared engine, Core Echo and Silent 144

The engineering half of the ten-game line built on the *Hidden Ones* novels.
Everything here is generated, signed and shipped from CI; no Xcode on the
authoring machine.

## Layout

```
project.yml                 XcodeGen definition (five modules + tests)
Sources/Shared              HiddenOnesKit — palette, motion, haptics, synth, panels
Sources/CoreEchoCore        G05 game rules, no SwiftUI, fully unit-tested
Sources/CoreEcho            G05 app shell, Metal shaders, grain pass
Sources/Silent144Core       G07 tower defence: maps, rules, battle sim, progress
Sources/Silent144           G07 app shell — Canvas battlefield, HUD, campaign chart
Tests                       XCTest target against the game rules
.github/workflows/build.yml test + simulator builds + screenshots on every push
```

`HiddenOnesKit` is the only thing shared across the ten titles. A game may add
to it, never fork it: one palette, one synth, one panel vocabulary is what makes
ten products read as a shelf.

## The kit

- **Palette** — ten accents, one per title; neutral instrument body; no pure
  white or black anywhere.
- **Motion** — two duration rails (220 / 320 ms) and three curves. Nothing
  animates outside them.
- **Haptics** — three gestures only: `tick`, `thud`, `pulse`.
- **ResonanceSynth** — AVAudioEngine with three generated layers (bed / pulse /
  air). No sample library, no licensed music; depth and heat drive the bed
  frequency and tempo.
- **InstrumentUI** — hairline panels with corner ticks, ruler scales drawn in
  Canvas, tabular readouts, one button style.

## G05 Core Echo

Descent from the surface to 6 800 m: twelve bands, sixty strata nodes, three
upgrade tracks, a heat lockout that forces you to vent, offline rig earnings
capped at eight hours, and a recalibration loop that trades a completed run for
permanent output. Price tier $1.99.

## G07 Silent 144

Tower defence on a route map: twelve maps (four base routes mirrored into
twelve), nine pads each, twenty waves each, three difficulties that trade enemy
health for how much core integrity you get. Three towers — fast sonar, splash
damper, long-range resonator — with a three-step upgrade ladder, plus one
ability: freeze the field for three seconds on a forty-second cooldown.

Data, not authorship: waves come from a closed-form curve (count, health,
spawn interval as functions of wave index and map index) and pads are sampled
perpendicular to the route, so 720 waves cost one function instead of 720
hand-written tables. Price tier $2.99.

## Build locally (if you ever have a Mac)

```
brew install xcodegen
xcodegen generate
xcodebuild test -scheme CoreEcho -destination 'platform=iOS Simulator,name=iPhone 16'
```

## CI

Push to `main`. The workflow installs XcodeGen, generates the project, runs the
unit tests, builds for the simulator, launches the app and uploads a screenshot
as an artifact — that screenshot is the visual check, since there is no device
attached to this machine.