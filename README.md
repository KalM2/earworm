# Earworm

A smart audiobook player for the Omarchy desktop — inspired by Smart AudioBook Player on Android.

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
- **Appearance** — six curated themes, with cover-art fit/crop and chapter-time display preferences
- **Responsive player** — shared accessible controls, narrow-window layouts, and a hidden button-state gallery
- **Metadata extraction** — reads title and author from audio file tags
- **Keyboard-first** — every action has a shortcut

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

## Building

```
bin/build
```

## Installing

```
bin/install
```

The app appears in the Omarchy launcher (`Super + Space`).

## License

MIT — includes patterns from Omacut (MIT, David Heinemeier Hansson). Bundled
fonts are separately licensed under the SIL Open Font License 1.1.
