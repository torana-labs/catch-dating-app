# Native Branding Assets

`generate_native_brand_assets.dart` keeps native launcher and splash branding
aligned with the design tokens in `design/tokens/catch.tokens.json`.

Run it after token or base icon changes:

```bash
dart run tool/branding/generate_native_brand_assets.dart
```

## The wordmark

No font sets the wordmark, so it is drawn once as outlines. `build_wordmark.py`
reads the brand name from `packages/brand/brand.json`, lowercases it and builds
it from the bundled Archivo variable face at `wght: 800`: the letters widen in
even steps from `wdth: 78` for the first to `wdth: 125` for the last, each
keeps its 78% sidebearings, the tracking is -30/1000 em, and the t's crossbar
reaches out into a plus while its curved foot stays. It needs fontTools
(`pip install fonttools brotli`):

```bash
python3 tool/branding/build_wordmark.py
```

It writes the outlines every surface draws, so none can drift:

- `tool/branding/wordmark.generated.json`: the one-line wordmark, the two
  stacked lines of the app icon (out over more), the `host` product line, and
  the metrics that place them
- `packages/catch_ui/lib/src/brand/catch_wordmark_outline.dart` and
  `packages/web-ui/src/components/catchWordmarkOutline.ts`: the one-line
  outline for Flutter and the website (`CatchWordmark` in React)
- `assets/branding/outmore_wordmark.svg`: a preview

## Icons and marks

`generate_catch_icon.swift` draws the icons and Host marks from those
outlines:

- the app icon: out over more, white on ink, scaled so more than half of the
  last letter runs off the right edge
- the Host icon: the same, with `host` in coral under it
- Android adaptive icon foregrounds: the same stack about 10% smaller so it
  stays inside the safe zone of any launcher shape, white for production and
  ink for dev (dev turns the icon over onto the light tile, as its corner
  ribbon would fall outside most shapes)
- web manifest maskable icons on the same safe-zone stack
- the Host splash marks and logo: the wordmark and `host` on one line, in
  ink and deep coral on light grounds and night ink and coral on dark, for
  Host's web and desktop startup screens and the web splash
- the Host launch mark: the Consumer launch mark with the Host icon's coral
  `host` under it at 60% size, the whole lockup centred
- the wordmark alone in ink and night ink, which
  `website/scripts/renderPreviewCards.mjs` sets on the link-preview cards

The Consumer launch mark is out over more in cream, in a 288pt square at 4x
(Android 12's splash icon size), at 0.04pt to the font unit and centred on the
wider second line, exactly where the launch reel's first Flutter frame draws
the stack (`CatchBrandReelLayout`), so removing the native splash changes no
pixel. The reel's own words (run, dance, meet; tonight, together, again) come
from `build_wordmark.py` as
`packages/catch_ui/lib/src/brand/catch_brand_reel_outlines.dart`. The in-app
loading screen's splash marks still type `Outmore_`. Nothing here may
fall back to a platform system font:

```bash
swift tool/branding/generate_catch_icon.swift
```

It regenerates:

- `assets/branding/catch_icon.png`, `catch_icon_square.png` and
  `catch_icon_round.png`
- `assets/branding/catch_icon_foreground.png` and
  `catch_icon_foreground_dev.png`
- `assets/branding/catch_hosts_icon.png`,
  `catch_hosts_icon_foreground.png` and `catch_hosts_icon_foreground_dev.png`
- `assets/branding/catch_icon_maskable.png` and
  `catch_hosts_icon_maskable.png`
- `assets/branding/catch_host_splash_mark_light.png` and `_dark.png`
- `assets/branding/catch_host_launch_mark.png`
- `assets/branding/catch_hosts_logo.png`
- `assets/branding/catch_wordmark_mark_{light,dark}.png`: the wordmark alone,
  for the website's link-preview cards
- `assets/branding/catch_splash_mark_{light,dark}.png` and
  `catch_launch_mark_{light,dark}.png` (the Consumer typed marks)

`generate_native_brand_assets.dart` regenerates:

- the Consumer native splash colors in `apps/consumer/pubspec.yaml`
- `assets/branding/generated/catch_icon_dev.png`
- `assets/branding/generated/catch_icon_host_dev.png`
- `assets/branding/generated/catch_icon_host_prod.png`
- Android `consumerDev` launcher icon resource overlays
- Android `hostDev`/`hostProd` launcher icon resource overlays
- Android adaptive icons for every source set: `ic_launcher_foreground` at
  108dp, `mipmap-anydpi-v26/ic_launcher{,_round}.xml` with the foreground as
  its monochrome layer too, and the `ic_launcher_background` colour (ink for
  production, the light tile for dev)
- iOS `AppIcon-dev`, `AppIcon-host-dev` and `AppIcon-host-prod` asset catalogs
- the macOS `AppIcon-dev` asset catalog
- the independent `apps/consumer` production and dev Android/iOS
  launcher resources
- the Consumer native splash colours (the theme's `ground`: white in light,
  ink in dark, the first-run canvas) and the iOS launch-screen constraints
  that centre the 288pt launch mark
- the Host iOS/Android launch assets, on night ink in both themes (the
  backgrounds and the Android 12 splash colour), and the Host iOS
  launch-screen storyboard, which centres the 288pt Host launch mark where
  the boot screen's first Flutter frame draws it
- `tool/branding/native_branding.generated.json`

Consumer production uses `assets/branding/catch_icon.png`; the native-brand
generator projects it into the default Android/iOS catalogs in
`apps/consumer` and projects its ribboned variant into the dev catalogs.
Host production uses the stacked icon with `host` under it as its base, through the
generated `AppIcon-host-prod` catalogs and Android `hostProd` launcher
resources. Host's native launch screen and boot screen draw the Host launch
mark and never play the reel; its web and desktop startup screens use the
one-line light/dark Host splash marks.
Dev flavors use a diagonal corner ribbon, so internal builds stay
visually distinct without covering the consumer or host wordmarks.

`flutter_native_splash:create`, run from `apps/consumer`, owns the Consumer
base launch-screen assets (Android drawables, iOS launch images, web splash)
and may replace the storyboard. Run `generate_native_brand_assets.dart` after it so the
Consumer launch geometry and the Host launch screen are reapplied from source. After a token change, also run the
generator before it: `flutter_native_splash:create` reads its colors from
`apps/consumer/flutter_native_splash.yaml`, and the generator is what writes
them there.

Launcher icons have no third-party generator: this generator owns every native
launcher catalog. Do not reintroduce `flutter_launcher_icons`; it rewrites the
Consumer Xcode project's per-flavor `ASSETCATALOG_COMPILER_APPICON_NAME`, so
dev builds would show the production icon. The Consumer web icons
under `apps/consumer/web/icons` are static copies of `catch_icon.png` (the
maskable ones of `catch_icon_maskable.png`), as is the Consumer macOS
`AppIcon` catalog. The Host web icons and the Host iOS and macOS
`AppIcon` catalogs are static copies of `generated/catch_icon_host_prod.png`
(the maskable web icons of `catch_hosts_icon_maskable.png`),
and the Host web splash images of the Host splash marks; resize them from
those sources after the generators run, with an area-averaging (box) filter.
A cubic or nearest-neighbour shrink leaves the letter edges stair-stepped at
home-screen sizes.
