<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Clack app icon">
</p>

<h1 align="center">Clack</h1>

<p align="center">
  Mechanical keyboard sounds for your Mac.<br>
  <a href="https://github.com/Alif-Hassan/clack/releases/latest"><b>Download for macOS</b></a>
</p>

Clack lives in the menu bar and plays a switch sound for every key you press, in any app.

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

**Requirements:** macOS 14 Sonoma or later, on an Apple Silicon or Intel Mac.

### 1. Download

Go to the [latest release](https://github.com/Alif-Hassan/clack/releases/latest) and download **`Clack-x.y.z.dmg`** under **Assets**.

### 2. Move it to Applications

Open the DMG and drag **Clack** onto the **Applications** folder. Then eject the DMG.

### 3. Open it the first time

This build isn't notarized by Apple yet, so macOS blocks it the first time:

1. Open **Clack** from Applications. macOS says it can't verify the app. Click **Done** (or **OK**).
2. Open **System Settings → Privacy & Security** and scroll down to the **Security** section.
3. Next to *"Clack" was blocked to protect your Mac*, click **Open Anyway**, then confirm with your password or Touch ID.

You only do this once.

**If there's no Open Anyway button**, or macOS says Clack "is damaged", open **Terminal** and run:

```bash
xattr -dr com.apple.quarantine /Applications/Clack.app
```

This removes the "downloaded from the internet" flag macOS puts on the app. Then open Clack again.

### 4. Allow Input Monitoring

Clack needs this to know *that* a key was pressed so it can play a sound.

1. When Clack asks, click **Open System Settings**. Or go to **System Settings → Privacy & Security → Input Monitoring** yourself.
2. Turn on **Clack**. If it isn't listed, click **+** and choose **Clack** from Applications.
3. If macOS asks you to quit and reopen Clack, do so.

Start typing. You should hear it. The keycap icon in the menu bar opens the sound packs and settings.

### Uninstall

Quit Clack from its menu bar icon, delete **Clack** from Applications, and remove it from the Input Monitoring list.

## Privacy

Clack runs entirely on your Mac. It doesn't connect to the internet, has no account, and doesn't record or store what you type. It only uses which key was pressed, to choose the sound's pitch and stereo position, and keeps simple counts like typing speed for the pet.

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

## License

[MIT](LICENSE) © 2026 Alif Hassan
