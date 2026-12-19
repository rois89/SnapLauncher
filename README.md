# SnapLauncher

A free, open-source macOS menu bar app that listens for a finger snap and
launches an app of your choice. Everything runs locally on your Mac, no
audio is ever sent anywhere, there is no telemetry.

Built entirely from the command line with `swiftc`, no Xcode.app required,
only Xcode Command Line Tools.

## Why there's no ready-made model to download

The snap detector is a small on-device sound classifier, trained on
recordings of *your own* snap, *your own* voice, and *your own* room's
background noise. That's what makes it reliable instead of triggering on
every random sound. It also means there's no single model that works well
for everyone, so after building the app, you train your own copy using the
built-in training window. This takes a few minutes.

## Requirements

- A Mac (this has only been tested on Apple Silicon; it has not been
  verified on Intel Macs, though it should compile natively either way
  since you build it yourself)
- Xcode Command Line Tools: `xcode-select --install` (no full Xcode needed)
- Microphone access, granted when the app asks

The exact minimum macOS version needed isn't something I can state with
confidence, it was built and tested on a current macOS release with a
recent Swift toolchain. If it fails to build on an older macOS, that's
most likely why.

## Setup

1. Clone this repository and `cd` into it.
2. Build the app:
   ```
   bash build.sh
   ```
3. Launch it:
   ```
   open SnapLauncher.app
   ```
4. Click the ear icon in the menu bar and grant microphone access.
5. Click **Voice & Snap Training…** and record a handful of clips in each
   category (snap, speech, ambient noise). More, and more varied, clips
   generally give better results.
6. Train your personal model:
   ```
   cd Training
   bash train.sh
   ```
   (You can also retrain later from **Preferences → Retrain Now**.)
7. Back in the app, open **Preferences**, choose the app you want to
   launch (for example, the Claude desktop app), and set a confidence
   threshold.
8. Click **Start Background Listening**. Snap your fingers near the Mac
   to trigger a launch.

## How it works

- **AVFoundation** captures live microphone audio.
- **Create ML** (`MLSoundClassifier`) trains a small sound classifier from
  your recorded Snap / Speech / Ambient clips.
- **SoundAnalysis** (`SNAudioStreamAnalyzer` + `SNClassifySoundRequest`)
  runs that trained model continuously against live audio.
- A launch only happens when the top classification is "Snap" at or above
  your chosen confidence threshold, with a minimum gap between triggers
  (debounce) so one snap doesn't fire repeatedly.
- **NSWorkspace** launches the app you picked in Preferences.

## Privacy

Nothing leaves your Mac. Training clips are stored in
`~/Library/Application Support/SnapLauncher/`, and the trained model stays
on disk locally. There is no network access of any kind in this app.

## License

MIT, see `LICENSE`. Use it, change it, share it, no attribution required
(though appreciated).
