# Golden visual-regression harness

Deterministic golden tests are Catch's automated substitute for the light/dark +
Dynamic-Type visual QA that can't be eyeballed in CI. They guard the UI-elevation
migration (token re-skin, the 186-site sizing pass, the activity re-grade) from
**silent** visual breakage.

## Where goldens live

Since P2.1 (amendment G) the library's own golden families live with the
library: every test that renders only `package:catch_ui` and
`package:catch_tokens` is in `packages/catch_ui/test/goldens`, with its
baselines, its own `flutter_test_config.dart`, comparator, `golden_pump.dart`
(in `CatchTheme`) and font loader. That covers the component families moved
from here and the system families for Root, Surface, Text roles, Icon and
Stack. This folder keeps the goldens that import the app or the platform
(`avatar_family`, `design_system_sheet`, `entity_material`, `profile_view`)
and the Widgetbook corpus baselines.

## Run

```bash
flutter test test/goldens                    # the app goldens left here
flutter test --update-goldens test/goldens   # regenerate them (review the diff!)
cd packages/catch_ui && flutter test --concurrency=1 --tags=golden  # the library's
```

Baselines live in `test/goldens/baseline/<name>.<light|dark>.png` and
`packages/catch_ui/test/goldens/baseline/`.

These tests are tagged `golden`. The Ubuntu Flutter CI unit/widget step, and
the Linux "Catch UI package tests" job, run with `--exclude-tags=golden` because
the committed baselines are macOS-rendered.
The dedicated macOS lane uses `CatchGoldenFileComparator`
(`packages/catch_goldens`). It reads each picture in blocks of 12 by 12 pixels
and rejects one with more than 6 clearly changed pixels in any block: edge
noise measured at most 4, and a real change, even one swapped icon, starts at
8. A second limit, on the share of pixels that differ at all, catches a tint
too faint for the first. App goldens keep it at
0.30%: their reviewed hosted-runner variance is at most 0.29%.
The larger, text-heavy Widgetbook corpus uses a separately checked 0.60%
tolerance after its macOS 26 arm64 CI diffs measured at most 0.5188% against
macOS 27 authoring baselines. The reviewed differences are confined to
anti-aliased text/icon edges. Larger visual drift still fails and emits
Flutter's normal master, test, isolated-diff, and masked-diff artifacts.

## What's covered

| Golden | What it locks |
|---|---|
| `design_system_sheet` | All `CatchTokens` color roles + activity pigments, the full `CatchTextStyles` ramp (serif/sans/mono, weights, italic), and the activity-art duotone + pattern + glyph — light **and** dark. |
| `adaptive_tab_bar_ios_chrome` (package) | Floating/glass `CatchTabBar` chrome, 64/48/8 dock-indicator geometry, active-label pill, badge placement, safe-area offset, and light/dark token mapping on iOS. |
| `adaptive_tab_bar_android_chrome` (package) | Anchored `CatchTabBar` chrome, 64/48/8 dock-indicator geometry, active-label pill, badge placement, safe-area behavior, and light/dark token mapping on Android. |
| `root_family`, `surface_family*`, `text_roles*`, `icon_family`, `stack_family*` (package) | The system Root, Surface, Text roles, Icon and Stack in day and night. |
| `legacy_text_atoms` (package) | The kicker atom. |

Add coverage as components stabilize (ticket card, polaroid, profile sections, …).

## Widgetbook corpus

The separate Widgetbook package executes every designated use case through
`widgetbook_golden_test_core`'s generated-directory traversal and a thin Catch
renderer adapter. A case is designated when its type's file lives in a golden
source root (`catch_ui` primitives, components and patterns, the Riverpod
adapters, and app shared widgets). Every designated case renders in light and
dark; cases under `widgetbook/lib/primitives/` and `widgetbook/lib/geometry/`
also render at text scale 2.0. The reviewed images live under
`test/goldens/baseline/widgetbook/`: the eight original reference filenames
stay stable, and the rest use deterministic source-derived ids under
`corpus/`.

The inventory test (`generator visits every registered case and every
designation once`, which pull requests run on Linux) holds the corpus to the
designations rather than to a count:

- every committed image is `<stem>[@2.0][.page-N].<light|dark>.png` of a
  designated case, at a scale that case renders;
- each scale has the same frames in light and dark, pages run from 1 with no
  gap, and a case is either one frame or pages, never both;
- a scale 2.0 set has a scale 1.0 set beside it;
- every `@widgetbook.UseCase` joins a generated registration.

`--update-goldens` writes images but never deletes them. A case that is
renamed, removed, or moved out of a golden source root leaves images this test
rejects, and so does a case that switches between one frame and pages: delete
the old files in the same pull request. A new case needs no other edit; the
macOS lane renders its images.

The test does not require every designated case to have images: a new case
has none until the macOS lane renders them. So a case whose images are all
deleted by mistake still passes here. Only the macOS goldens run reports it,
as a missing baseline. A green inventory test means no image is stale, not
that every case has one. State declarations remain in Widgetbook source. Shared
catalog, device, sheet, provider, and case scopes live in
`widgetbook/lib/support/widgetbook_harness.dart`.

```bash
cd widgetbook
flutter pub get
dart run build_runner build
flutter test test/primitive_goldens_test.dart
flutter test test/primitive_goldens_test.dart # consecutive determinism check
```

These tests reuse `matchCatchGolden`, `loadCatchTestFonts`, and
`CatchGoldenFileComparator` with the reviewed Widgetbook-only 0.60% share.
Run the same command with `--update-goldens` to regenerate and review the
images. Every CI run renders the corpus once; the nightly full validation
renders it a second time in sequence as a determinism check.

The corpus runner selects its cases through
`widgetbook/test/support/triage_inventory.dart`, a Dart syntax inventory that
follows local helper and scope references and reconciles generated
registrations with annotations.

## Adding a golden

```dart
// test/goldens/my_widget_test.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/golden_pump.dart';

void main() {
  testWidgets('my widget', (tester) async {
    await matchCatchGolden(tester, 'my_widget', builder: (context) => const MyWidget());
    // Optional Dynamic-Type variant:
    // await matchCatchGolden(tester, 'my_widget@1.5', textScale: 1.5, builder: ...);
  });
}
```

`matchCatchGolden` pumps inside the real `AppTheme`, renders **light + dark**, pins
devicePixelRatio to 1.0 on a fixed surface, and leaves font/layout failures
visible. It first empties the engine's store of measured text, which would
otherwise move some text by a pixel depending on which tests ran before; so a
case run alone draws the same picture as the full run. Avoid `Image.network` in goldens (it loads nothing in tests) — use
activity art or inject a fake image.

## How fonts work (the tricky part)

Goldens load the same package-owned font assets the app ships from
`packages/catch_ui/assets/fonts`, registering branded families under
`packages/catch_ui/<family>` as Flutter does at runtime:

1. `flutter_test_config.dart` registers Archivo and IBM Plex Mono via
   `FontLoader`; deterministic Roboto files stand in for the concrete platform
   function-family aliases.
2. Archivo weights/widths are driven through `FontVariation` in `CatchFonts`.
3. Mono uses the bundled per-weight statics.

This is **test-only** — no fonts are added to the app bundle. If `CatchFonts`
changes the display face, re-probe the emitted family names and update the loader.

## ⚠️ Platform determinism

Golden PNGs are **platform-specific** (font rasterization differs across macOS /
Linux). The committed baselines were generated on **macOS**. Run golden tests on
the pinned macOS CI platform; the narrow comparator tolerance handles rasterizer
noise between developer and hosted macOS machines. Never raise either limit to
make a visual change pass. Treat a golden diff as "review the change," not "auto-fail"
— regenerate only when the change is intended.

## CI

Do not run these PNG goldens in the default Ubuntu Flutter CI job. Run
`flutter test test/goldens` on the pinned platform alongside visual-review gates
(see `docs/release_operations.md`). A diff above the suite's checked tolerance
means a reviewer must confirm the visual change and regenerate baselines.
