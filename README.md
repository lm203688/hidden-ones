# Hidden Ones — shared engine and six titles

The engineering half of the ten-game line built on the *Hidden Ones* novels.
Everything here is generated, signed and shipped from CI; no Xcode on the
authoring machine.

## Layout

```
project.yml                 XcodeGen definition (kit + four games + tests)
Sources/Shared              HiddenOnesKit — palette, motion, haptics, synth, panels
Sources/CoreEchoCore        G05 game rules, no SwiftUI, fully unit-tested
Sources/CoreEcho            G05 app shell, Metal shaders, grain pass
Sources/Silent144Core       G07 tower defence: maps, rules, battle sim, progress
Sources/Silent144           G07 app shell — Canvas battlefield, HUD, campaign chart
Sources/DeadMoundCore       G01 survivor rules: RNG, heroes, 28 weapons, talents, meta
Sources/DeadMound           G01 app shell — Canvas arena, HUD, level-up picker, stick
Sources/TinnitusCore        G02 waveform model, scoring, 4-act catalogue, WAV export
Sources/Tinnitus            G02 app shell — oscilloscope Canvas, knobs, AVAudioEngine voice
Sources/MemorySeaCore       G08 merge board, 60-tier chain, 120 orders, 40 narratives
Sources/MemorySea           G08 app shell — 5×6 board, caustic shader, archive
Sources/DyatlovCore         G03 12 case files, 9 witnesses, unique-solution proof
Sources/EchoOfDyatlov       G03 app shell — tent section, clue cards, deduction table
Tests                       XCTest target against the game rules
.github/workflows/build.yml test + simulator builds + screenshots on every push
.github/workflows/shots.yml two-device store screenshots via `--screen=` fixtures
.github/workflows/record.yml simulator walkthrough recording per app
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

## G01 Dead Mound

Survivor on a buried city: eight-minute runs, movement-only steering and
auto-fire, echo surges at 2:00 / 4:00 / 6:00 that bring a boss, and a kill-fed
ECHO gauge that pays out a full-board pulse every thirty charges. Six walkers,
four maps (each locked behind the previous), fourteen base weapons with a
catalyst-driven evolution each, five passive slots, sixty talents in four
fifths and a meta that banks ash between descents. Rules are pure Foundation
(no SwiftUI, no Combine) and were balance-run headless on Linux. Price $2.99.

## G02 Tinnitus

Shape the ringing. Each of forty segments shows a target trace on one
oscilloscope; five knobs (pitch step on a pentatonic ladder, phase, envelope,
noise, decay) move your own trace until the two overlap. The score is
normalised waveform overlap, not a beat clock; three difficulties trade coarse
knobs and a 0.86 threshold for fine knobs and 0.96. Clearing all forty on
Murmur opens Free Shaping, where ten captured steps become a thirty-second
mono 16-bit WAV export and share sheet. Price $2.99.

## G08 Memory Sea

Merge recovered memory fragments on a 5×6 board: sixty tiers, five chapters,
120 client orders and forty narrative pages (one unlocked every three orders,
independent of board shape). Tidal Draw is unlimited and Release always opens
space, so there is no energy, timer or hard deadlock. Price $3.99.

## G03 Echo of Dyatlov

Twelve frozen scenes across three chapters, each with nine fictional expedition
members, four evidence cards, two contradictory statements and one deduction
table: WHO, WHEN, WHY. Every wrong option is ruled out by the clue graph (data
level unique-solution proof); wrong submissions are recorded, not penalised, and
hints only mark a guaranteed-wrong cell. Cases 11 and 12 are synthesis files
that fold the first ten scenes together. Price $3.99.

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