# Earworm

A calm audiobook player for the Omarchy desktop, made for settling into a story.

## Features

- **Library management** — point it at a folder; each subfolder with audio files becomes a book
- **Per-book progress** — remembers where you left off in every book
- **Book categories** — New, Started, Finished
- **Variable playback speed** — 0.25x to 4.0x, adjust with `[` and `]`
- **Time remaining** — chapter and whole-book time remaining is adjusted for playback speed
- **Chapter navigation** — auto-detects chapters from files, auto-advances
- **Sleep timer** — pause playback after 5–60 minutes
- **Bookmarks** — save optional notes, jump back to positions, and undo accidental deletion
- **Cover art** — detects cover images in book folders
- **Listening preferences** — Light, Dark, or System appearance; readable accent presets; optional Omarchy accent following; cover-art framing and chapter-time display
- **One cohesive interface** — coordinated light and dark palettes, generous spacing, accessible controls, and bundled outline icons
- **Responsive player** — collapsible chapter sidebar on wide windows, compact chapter navigation on narrow windows, and accessible playback controls
- **Metadata extraction** — reads title and author from audio file tags
- **Keyboard-first** — playback, navigation, and common library actions have shortcuts

## Keyboard Shortcuts

| Key | Action |
|-----|--------|
| `Space` | Play / Pause |
| `←` | Back 10 seconds |
| `→` | Forward 30 seconds |
| `P` | Previous chapter |
| `N` | Next chapter |
| `[` | Slow down |
| `]` | Speed up |
| `B` | Add bookmark |
| `S` | Sleep timer |
| `C` | Chapters view |
| `M` | Bookmarks view |
| `H` | Toggle the chapter sidebar in the player |
| `T` | Listening preferences |
| `O` | Open folder |
| `Esc` | Back / Close |
| `?` | Show shortcuts |
| `Q` | Quit |

## Supported Formats

MP3, M4A, M4B, OGG, Opus, FLAC, WMA, WAV, AAC

## Fonts

The interface bundles Inter for body text and Syne for display text. Both are
licensed under the SIL Open Font License 1.1; their license texts are in
`src/fonts/`.

## Appearance and platforms

Appearance settings are saved between launches. Choose Light, Dark, or System;
System follows the operating system's color-scheme preference. Accent presets
are available on every platform. Following the active Omarchy accent is an
optional Linux-only setting.

Linux uses the xdg-desktop-portal folder picker over D-Bus. Other platforms use
the native Qt folder picker. Linux is the tested platform; Windows and macOS
builds have not yet been verified, and their Qt Multimedia backends and codec
support may require platform-specific setup.

## Building and installing

On Linux, build with:

```
bin/build
```

For Windows or macOS, open `earworm.pro` in Qt Creator with a Qt 6 desktop kit.
The project requires Qt Quick, Qt Quick Controls, Qt Multimedia, Qt SVG, and Qt
Widgets; Linux additionally uses Qt D-Bus.

`bin/install` builds and installs the Arch package and is intended for Omarchy:

```
bin/install
```

The app appears in the Omarchy launcher (`Super + Space`).

## License

MIT — includes patterns from Omacut (MIT, David Heinemeier Hansson). Bundled
fonts are separately licensed under the SIL Open Font License 1.1.
