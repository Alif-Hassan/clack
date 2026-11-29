# Clack

Mechanical keyboard sounds for your Mac. Clack lives in the menu bar and plays a switch sound for every key you press, in any app.

Every sound is synthesized in real time. There are no audio samples, and nothing you type is stored or sent anywhere.

## Features

- **20 sound packs**: Thock, Creamy, Clicky, Linear, Hushed, Tactile, Pillowy, Clunky, Chunky, Buckling Spring, Typewriter, 8-bit, Bubble, Piano, Rain, Paws, Kalimba, Woodblock, Marbles, Laser
- **Per-key variation**: each key has its own pitch, so typing sounds like a real board
- **Stereo position**: keys on the left sound from the left, keys on the right from the right
- **Big key sounds** for Space, Return and Backspace, plus an optional **key release** sound
- **Song Mode**: plays a melody one note per keystroke
- **Keycap pet**: a small desktop companion that reacts to how fast you type
- **Quiet while the mic is in use**, so calls stay clean
- **Break reminders**, launch at login, and a ⌃⌥M shortcut to mute

## Install

1. Download `Clack-x.y.z.dmg` from [Releases](../../releases).
2. Open it and drag **Clack** to **Applications**.
3. Open Clack. macOS will say it can't verify the developer, because this build isn't notarized yet. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
4. When asked, turn on Clack under **System Settings → Privacy & Security → Input Monitoring**. Clack only uses this to know *that* a key was pressed, so it can play a sound.

Requires macOS 14 Sonoma or later. Runs natively on Apple Silicon and Intel.

## Build from source

Needs the Xcode command line tools (`xcode-select --install`).

```bash
./build.sh            # builds build/Clack.app (universal)
./build.sh --install  # builds and copies to /Applications
./make_dmg.sh         # packages build/Clack-<version>.dmg
```

Ad-hoc builds lose the Input Monitoring permission each time you rebuild. Remove Clack from the Input Monitoring list and add it again after a rebuild.

### Signed and notarized release

With an Apple Developer ID, `build.sh` and `make_dmg.sh` sign with hardened runtime when `SIGN_ID` is set, and `notarize.sh` notarizes and staples the DMG. See the comments at the top of `notarize.sh`.

## How it was made

Clack started as an interactive Claude Artifact, a web page used to design the sounds and the interface, and was then rebuilt as this native Swift app with Claude Code.

## Project layout

| Path | What it is |
| --- | --- |
| `Sources/Synth.swift` | Sound synthesis: noise, filters, tones, instruments |
| `Sources/Packs.swift` | The 20 sound packs and Song Mode melodies |
| `Sources/Engine.swift` | Settings, key listener (event tap), audio engine, mic monitor |
| `Sources/Pet.swift` | Typing stats and the keycap pet |
| `Sources/main.swift` | Menu bar app and menu |
| `Tools/make_icon.swift` | Generates `Resources/Clack.icns` |
