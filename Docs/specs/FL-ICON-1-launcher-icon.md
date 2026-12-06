# FL-ICON-1 — Launcher icon for the Flutter app

Replaces the default Flutter launcher icon in `/FrontendFlutter` with a custom one. Android only (the app is
Android-only). Small, self-contained change; no backend or app-code changes.

## Decision (owner)

Chosen from five fork-and-spoon variants of the chef's hat: **chef's hat, tilted, with a medal in the corner that
carries a crossed fork and spoon**, on the app's warm amber → tomato-red gradient, with two small twinkles.
Plain geometric shapes only: no brand marks (Michelin's star symbol and mascot are trademarks), and the medal uses a
fork and spoon rather than a star.

## What ships

| File (in `FrontendFlutter/assets/icon/`) | Role |
|---|---|
| `src/icon.svg` | Source of truth, legacy square icon (cropped to the visible 72 × 72 dp window) |
| `src/background.svg`, `src/foreground.svg` | Source of truth, adaptive layers (108 × 108 dp canvas) |
| `src/monochrome.svg` | Source of truth, single-colour layer for Android 13 themed icons (details knocked out with a mask) |
| `icon.png`, `icon_background.png`, `icon_foreground.png`, `icon_monochrome.png` | 1024 × 1024 renders of the above; committed because they are what `flutter_launcher_icons` reads |

`flutter_launcher_icons: ^0.14.4` (the version the sibling apps use) generates the Android resources:
legacy `mipmap-*/ic_launcher.png`, adaptive `drawable-*/ic_launcher_{background,foreground,monochrome}.png`
and `mipmap-anydpi-v26/ic_launcher.xml`. The manifest already points at `@mipmap/ic_launcher` and is unchanged.
`adaptive_icon_foreground_inset: 0` because the foreground is already drawn inside the safe zone.

## Safe zone

Android crops an adaptive icon to the central **72 dp** of the 108 dp canvas (a circle on many launchers) and only
guarantees the central **66 dp** is always visible. The artwork is fitted so every visible pixel is within the 66 dp
circle (measured: farthest pixel 310 px; the limit is 313 px of 1024). Earlier concept sheets drew the whole 108 dp
canvas, so the real icon appears larger than in those sheets.

## Regenerating

```powershell
pwsh FrontendFlutter/tool/icon/render-icons.ps1      # SVG -> PNG with headless Chrome/Edge
cd FrontendFlutter; dart run flutter_launcher_icons  # PNG -> Android resources
python tool/icon/verify_icons.py [preview_dir]       # measures size, opacity, safe zone, themed layer
```

The render script waits for the browser to finish writing each PNG (the launcher process exits first) and retries.
`verify_icons.py` fails if a file is not 1024², the opaque layers have transparency, the foreground or themed layer
leaves the 72 dp window, or the themed layer is not a single colour with knocked-out details; with a directory it also
writes a contact sheet showing round, squircle and themed renderings plus 48 px and 96 px sizes.

## Verification

- `verify_icons.py`: all checks pass.
- Built the debug APK with the new icon and installed it on the Redmi Note 9 Pro (see PR for the result).

## Not in scope

iOS (no iOS target), a splash screen, a different launcher label (stays "Рецепти"), and per-season icon variants.
