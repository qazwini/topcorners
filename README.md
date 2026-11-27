<p align="center"><img src="icon/icon_1024.png" width="160" alt="TopCorners icon"></p>

# TopCorners

On MacBooks with rounded display corners, full-screen apps start just below the
notch / menu bar area. The bottom of the app gets the rounded hardware corners,
but the top is square, so the app looks lopsided.

TopCorners draws two small black corner caps right under the menu bar area (and
optionally paints that area black), so full-screen apps look like they sit on a
screen with **four** rounded corners.

- Only active in **macOS full-screen apps**, never on the regular desktop.
- Only on the **built-in display**. External monitors are left alone.
- Click-through overlays. Menus and popovers still draw on top.
- No menu bar icon, no special permissions.

## Install

Requires macOS 13+ and the Xcode command-line tools (`xcode-select --install`).

```bash
./build.sh
```

This builds `TopCorners.app`, installs it to `/Applications`, and launches it.

## Settings

TopCorners has no menu bar icon. To open its settings, **open the app again**
while it's running (double-click it in Applications or use Spotlight).

| Setting | What it does |
| --- | --- |
| Rounded top corners | Turns the effect on or off |
| Black menu bar | Fills the area above the app with black |
| Radius | Corner radius in points (32 matches recent MacBook Pros) |
| Shape | Continuous (Apple-style squircle) or circular |
| Launch at login | Starts TopCorners when you log in |

## How it works

- Detects a full-screen Space by reading the current Space's type from the
  private SkyLight framework (read-only, loaded with `dlsym`). If that symbol
  ever disappears, the app just does nothing.
- Finds where the full-screen app's content starts from window bounds (via
  `CGWindowListCopyWindowInfo`, which needs no Screen Recording permission).
- Draws the corner caps in borderless, click-through windows that sit just
  below the menu bar's window level.

## Icon

The icon is drawn in code. To regenerate it, edit `icon/make_icon.swift` and run:

```bash
icon/make_icns.sh
```
