# Shutter

![Shutter's window](screenshot.png)

A camera for Omarchy: one window, one camera, photos and clips from the keyboard.
It follows the desktop as it is — the theme's light or dark palette, accent,
window rounding and language, live — and saves what it takes where pictures
belong.

Photos are JPEGs at the camera's best format in `~/Pictures/Shutter`, clips are
H.264 MP4s with AAC sound in `~/Videos/Shutter`. Names sort by the time they
were taken, and a second shot in the same second gets a counter:

```
Pictures/Shutter/IMG_2026-12-08_18-31-02.jpg
Videos/Shutter/VID_2026-12-08_18-31-02.mp4
```

## What it does

- **Space** takes a photo, or starts and stops a clip — one key, whichever mode
  is showing.
- A timer of 0, 3 or 10 seconds for photos, counted down in the middle of the
  window; Escape calls it off.
- The preview can be mirrored, the way a call is, without flipping the picture
  that gets saved.
- Sound can be left out of clips with one key.
- The camera, the mode, the timer and the two switches are remembered between
  runs.
- The camera's real format is shown, and a camera that is missing or fails says
  so in the window rather than leaving a black rectangle.

## Shortcuts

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
| `?` | The shortcuts (`F1`) |

## Building

Everything it needs is part of Omarchy: Qt 6 (base, declarative, multimedia, SVG
and Wayland modules), `ffmpeg`, CMake and a C++ compiler.

```sh
bin/test        # builds, then runs the tests offscreen
bin/build
```

To look at the window without opening the camera:

```sh
omarchy agent look app -- ./build/shutter
omarchy agent look app --theme catppuccin-latte --language da -- ./build/shutter
omarchy agent look app --keys "?" -- ./build/shutter
```

In that mode the camera stays closed, so a picture of the window is never a
picture of the room it is in.

## Installing

```sh
cmake --install build --prefix ~/.local
```

That puts `shutter` in `~/.local/bin` and its entry and icon in the app
launcher (`Super + Space`).

The package itself belongs in [omacom/omarchy-pkgs](https://github.com/omacom/omarchy-pkgs),
not here; until it lands there, the install above is how it shows up in the
launcher.

## Layout

```
src/backend.{h,cpp}    the camera, the recorder, the timer, the folders
src/theme.{h,cpp}      the Omarchy palette and Hyprland's rounding, live
src/translator.{h,cpp} the Omarchy language, live
src/Main.qml           the window: layout, keys, nothing else
tests/                 the backend, the theme, the translator, the catalogs,
                       and the real window driven with keys
```
