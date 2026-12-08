# Shutter

**A camera for Omarchy.** One window, one camera, photos and clips from the
keyboard — following the desktop's theme and language as they change.

![Shutter's window, with no camera attached](screenshots/window.png)

<sub>Shutter with no camera attached: the window says so instead of showing a
black rectangle and leaving you to guess. Every screenshot here is the real
window, drawn offscreen with the camera closed.</sub>

## Why

Omarchy ships a video trimmer, a screen recorder, a PDF signer and a file
manager, but nothing to just *take a picture* with. Shutter is that: one camera,
two modes, one key.

- **Space** does the thing — a photo, or a clip started and stopped.
- **P** and **V** pick the mode, **T** the timer, **M** mirroring, **A** sound.
- The camera, the mode, the timer and both switches are remembered across runs.
- The live preview can be mirrored, and what gets saved is not.
- A camera that is missing or fails says so in the window, with a Retry.

## Keyboard

| Key | What it does |
| --- | --- |
| `Space` | Take a photo, or start and stop a clip |
| `P` / `V` | Photo or video |
| `T` | Timer: off, 3 s, 10 s |
| `Esc` | Cancel the countdown |
| `M` | Mirror the preview |
| `A` | Sound with clips |
| `O` | Open the last shot |
| `F` | Full screen |
| `Q` | Quit (`Ctrl+Q`, `Ctrl+W`) |
| `?` | These shortcuts (`F1`) |

![The shortcuts dialog](screenshots/shortcuts.png)

## Where the pictures go

Photos are JPEGs at whatever format the camera offers best, in
`~/Pictures/Shutter`; clips are H.264 MP4s with AAC sound in `~/Videos/Shutter`.
Names sort by the time they were taken, and a second shot in the same second
gets a counter rather than overwriting the first:

```
Pictures/Shutter/IMG_2026-12-08_18-31-02.jpg
Pictures/Shutter/IMG_2026-12-08_18-31-02-2.jpg
Videos/Shutter/VID_2026-12-08_18-31-02.mp4
```

## Following the desktop

- **The theme, live** — the whole palette from Omarchy's `colors.toml`, light or
  dark, whatever the accent is, plus Hyprland's `decoration:rounding` as the
  corner radius. Switching the theme updates the open window.
- **The language, live** — strings come from `src/i18n/<code>.json`, chosen by
  Omarchy's language file; English and Danish ship. A right-to-left language
  mirrors the window, and numbers go through the app's locale.
- **No hard-coded type or corners** — text size and rounding come from the
  desktop.

| Light theme, video mode | Danish, light theme |
| --- | --- |
| ![Light theme in video mode](screenshots/light-video.png) | ![Danish shortcuts dialog](screenshots/danish.png) |

## Install

```sh
bin/build
cmake --install build --prefix ~/.local
```

That puts `shutter` in `~/.local/bin` and its entry and icon where the app
launcher (`Super + Space`) looks for them. It needs Qt 6 (base, declarative,
multimedia, SVG and Wayland modules), `ffmpeg`, CMake and a C++ compiler — all
part of Omarchy.

The package itself belongs in [omacom/omarchy-pkgs](https://github.com/omacom/omarchy-pkgs),
not here; until a recipe lands there, the install above is how it reaches the
launcher.

## Develop

```sh
bin/test        # builds, then runs the tests offscreen
bin/build
```

`bin/test` covers the backend (naming, folders, the timer, modes, what it says
with no camera), the theme and the translator, the translation catalogs, and the
real `Main.qml` driven with keys — failing on any QML warning.

To see the window without opening a camera:

```sh
omarchy agent look app -- ./build/shutter
omarchy agent look app --theme catppuccin-latte --language da -- ./build/shutter
omarchy agent look app --keys "?" -- ./build/shutter
```

In that mode the camera stays closed, which is why a screenshot of this app is
never a picture of the room it was taken in.

## How it is built

Qt Quick for the window, C++ for the work: a `QMediaCaptureSession` with a
`QCamera`, a `QImageCapture` for photos and a `QMediaRecorder` for clips, all
behind `Backend`, so `Main.qml` only lays out and binds. The theme and the
translator watch Omarchy's files and Hyprland's event socket, so a theme or
language change lands in the open window.

```
src/backend.{h,cpp}     the camera, the recorder, the timer, the folders
src/theme.{h,cpp}       Omarchy's palette and Hyprland's rounding, live
src/translator.{h,cpp}  Omarchy's language, live
src/Main.qml            the window: layout, keys, nothing else
tests/                  the backend, theme, translator, catalogs, the window
```

## Not in it

No gallery, no editing, no filters, no cloud. It takes pictures and clips, then
gets out of the way.

## License

MIT. The starter files come from the Omarchy app templates (Omacut, Monologue
and the others), by David Heinemeier Hansson, under the same license.
