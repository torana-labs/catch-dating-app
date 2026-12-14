# Native Branding Assets

`generate_native_brand_assets.dart` keeps native launcher and splash branding
aligned with the design tokens in `design/tokens/catch.tokens.json`.

Run it after token or base icon changes:

```bash
dart run tool/branding/generate_native_brand_assets.dart
```

`generate_catch_icon.swift` renders the consumer single-line `Outmore_` launcher
mark from the bundled Archivo variable face at explicit `wght: 600` and
`wdth: 78` axes. The orange `_` is a glyph in the same baseline lockup, not a
separately stacked bar. It also renders the Consumer launch mark
(`catch_launch_mark_{light,dark}.png`): a 288pt square at 4x, Android 12's
splash icon size, set exactly as the Welcome reel sets its line (Archivo
`wght: 760`, `wdth: 78`, 46pt, -0.03em tracking, baseline 16pt below centre)
so the native splash, Flutter's first frame and the reel's first row are one
image. The generator renders the singular `Outmore Host` launcher, logo, and
light/dark splash marks from those same explicit Archivo axes; it must never
fall back to a platform system font:

```bash
swift tool/branding/generate_catch_icon.swift
```

It regenerates:

- `assets/branding/catch_icon.png`
- `assets/branding/catch_icon_square.png`
- `assets/branding/catch_icon_round.png`
- `assets/branding/catch_splash_mark_light.png`
- `assets/branding/catch_splash_mark_dark.png`
- `assets/branding/catch_launch_mark_light.png`
- `assets/branding/catch_launch_mark_dark.png`
- `assets/branding/catch_host_splash_mark_light.png`
- `assets/branding/catch_host_splash_mark_dark.png`
- `assets/branding/catch_hosts_logo.png`
- `assets/branding/catch_hosts_icon.png`
- Android production round launcher icon resources

`generate_native_brand_assets.dart` regenerates:

- the Consumer native splash colors in `apps/consumer/pubspec.yaml`
- `assets/branding/generated/catch_icon_dev.png`
- `assets/branding/generated/catch_icon_host_dev.png`
- `assets/branding/generated/catch_icon_host_prod.png`
- Android `consumerDev` launcher icon resource overlays
- Android `hostDev`/`hostProd` launcher icon resource overlays
- iOS `AppIcon-dev`, `AppIcon-host-dev` and `AppIcon-host-prod` asset catalogs
- the macOS `AppIcon-dev` asset catalog
- the independent `apps/consumer` production and dev Android/iOS
  launcher resources
- the Consumer native splash colours (the theme's `ground`: white in light,
  ink in dark, the first-run canvas) and the iOS launch-screen constraints
  that centre the 288pt launch mark
- the Host iOS/Android launch assets (on the theme's `ground`) and the Host
  iOS launch-screen storyboard, which pins the Host mark into the brand band
  at the top of the reading lane, where Flutter's `StartupBrandHeader` and
  sign-in hold it
- `tool/branding/native_branding.generated.json`

Consumer production uses `assets/branding/catch_icon.png`; the native-brand
generator projects it into the default Android/iOS catalogs in
`apps/consumer` and projects its ribboned variant into the dev catalogs.
Host production uses the two-line `Outmore Host` icon as its base, through the
generated `AppIcon-host-prod` catalogs and Android `hostProd` launcher
resources. Host native and Flutter startup frames use the separate
`Outmore Host` light/dark splash marks and never mount the Consumer Welcome reel.
Dev flavors use a diagonal corner ribbon, so internal builds stay
visually distinct without covering the consumer or host wordmarks.

`flutter_native_splash:create`, run from `apps/consumer`, owns the Consumer
base launch-screen assets (Android drawables, iOS launch images, web splash)
and may replace the storyboard. Run `generate_native_brand_assets.dart` after it so the
Consumer launch geometry and the Host-specific storyboard/assets are reapplied from source. After a token change, also run the
generator before it: `flutter_native_splash:create` reads its colors from the
pubspec, and the generator is what writes them there.

Launcher icons have no third-party generator: this generator owns every native
launcher catalog. Do not reintroduce `flutter_launcher_icons`; it rewrites the
Consumer Xcode project's per-flavor `ASSETCATALOG_COMPILER_APPICON_NAME`, so
dev builds would show the production icon. The Consumer web icons
under `apps/consumer/web/icons` are static copies of `catch_icon.png`, as is the
Consumer macOS `AppIcon` catalog. The Host web icons and the Host iOS and macOS
`AppIcon` catalogs are static copies of `generated/catch_icon_host_prod.png`,
and the Host web splash images of the Host splash marks; resize them from
those sources after the generators run.
