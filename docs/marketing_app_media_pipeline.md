---
doc_id: marketing_app_media_pipeline
owner: marketing_website
status: active
---

# Marketing App Media Pipeline

The website should not hand-author app screenshots. Marketing pages consume
records generated from `tool/marketing/capture_manifest.json`, and the sync
tool verifies canonical image provenance and website copies. CI derives current
outputs from its exact source before consuming them; tracked copies are not
CI freshness authority.

## Capture Lifecycle

Each capture has one of three statuses:

| Status | Meaning |
|---|---|
| `pending-fixture` | The website uses a checked-in placeholder until the synthetic demo fixture and screenshot harness are ready. |
| `active` | `sourcePath` must exist, is copied to `website/public/assets/app-screenshots/`, and CI compares source and website image bytes. |
| `paused` | The capture is excluded from the generated website manifest. |

When the synthetic host/member fixture is ready, flip the relevant capture from
`pending-fixture` to `active`, generate the app screenshot into its `sourcePath`,
then run:

```sh
node tool/marketing/sync_website_media.mjs --update
node tool/marketing/sync_website_media.mjs --check
```

## Website Contract

Pages ask for a capture by slot id and never name an image path:
`website/src/shared/media/captureSlot.ts` resolves the record with that id to
the props of `CatchAppCaptureImage` (`@catch/web-ui`, the website's T4
component for a capture in its device frame with its caption), which the page
renders. Pages receive the records as their `captures` prop. Every capture is
the screen alone, so the website draws the only frame: `captureSlot` passes
the record's device (`phone` for `generic-phone`, `tablet` for
`generic-tablet`) and `CatchAppCaptureImage` draws the screen in
`CatchDeviceFrame`. Playbook pages draw captures the same way: the hero's
screen loads with the page and every other one as the reader scrolls near it.
A page never shows a frame inside a frame. A
playbook section's media is a capture slot, a photo or a QR code: the
playbook contract has no kind for a drawn app screen, so an app screen on a
playbook page is always a capture (the drawn `excerpt` cards were retired on
20 Nov 2026).

### Smaller copies

Pages never send the full PNG to a browser that can take less. `npm run
build:next` first runs `tool/marketing/size_website_pictures.mjs`, which saves
WebP copies of every capture, and of the photos under `assets/marketing/` and
`assets/events/`, in `website/public/assets/sized/`. The widths come from
`website/src/shared/media/pictureSizes.ts`, the one rule the tool and the pages
share. The copies are build output, never committed: they are made after the
release has imported its verified captures, so they always match them.

`SitePictures` offers the copies to the image widgets of `@catch/web-ui`
(`CatchPictureProvider`), and each widget tells the browser how wide it draws
the picture. Storybook, unit tests and `next dev` without a build have no
copies and load the PNG or JPG itself, which stays every image's `src`.

### Generic devices

Captures and website frames show generic devices only (owner decision,
8 Nov 2026): nothing unique to Apple hardware, so no Dynamic Island, notch or
side buttons, in line with Apple's App Store marketing guidelines. The
manifest's phone device is `generic-phone`: the 402×874 screen with a 62pt top
and 34pt bottom safe area (`CaptureDevice.genericPhone`), which draws a clean
status bar (9:41, full signal, Wi-Fi and battery) in the top safe area. Like
the tablet and desktop devices it is unframed (owner decision, 19 Nov 2026):
the PNG is the screen alone at 2x, 804×1748, and the website draws the phone
in CSS. `tool/marketing/lib/capture_devices.mjs` is the one device table the
exporter, provenance, website sync and web renderer read; each device has a
`kind` (`phone`, `tablet` or `desktop`), and a phone web capture draws
Safari's bars. `frame_device_capture.dart` holds the same table and passes
unframed screens through. `iphone-17-pro` (1020×1964, drawn island) remains
supported for existing renders only.
`CatchDeviceFrame` (kind `phone`, `android` or `tablet`, optional tablet
`orientation`, `tilt`) frames a screen in CSS from one spec per kind, every
length a share of the frame width.

`website/src/app/marketingCaptures.ts` bundles
`website/public/assets/app-screenshots/manifest.json` at build time, so
server-rendered pages and link previews include the captures; nothing fetches
the manifest in the browser. `tool/marketing/sync_website_media.mjs` writes that
manifest from `capture_manifest.json`, adding each record's pixel size
and the `pages` that show it. Each record's caption is its authored caption.

In `capture_manifest.json`, `pages` and `scenario` (the demo world,
event and moment a capture shows, checked against
`tool/demo/demo_seed/scenarios/`) sit beside the existing presentation fields.
Neither is a render input. `kind: web-capture` selects the website renderer
and is part of that renderer's recipe.

`website/src/app/marketingCaptures.test.tsx` fails when:

- a page renders an unknown slot;
- a page renders a slot whose capture doesn't list that page;
- a capture lists a page that doesn't render it;
- feature code names an `/assets/app-screenshots/` path;
- a recorded size differs from the PNG.

The host landing (`/host/`) renders capture slots: its hero, tablet, guest
band and the night scene's screens. Most of its slots are `pending-fixture`:
a pending capture may name the pages that show it, and those pages render its
placeholder until the macOS capture lane renders the real screen and the slot
flips to `active`. A paused capture cannot name pages. Placeholders are drawn,
not hand-made: `node tool/marketing/sync_website_media.mjs --placeholders`
draws each pending capture's placeholder (a generic device with a neutral,
loading-style screen at the device's PNG size, so pages reserve the right
space) and writes the website manifest, leaving active records alone; `--check`
fails when a placeholder is not a PNG of its device's size. The OG
cards for `/host/` and `/host/apply/` still read two retired captures'
website PNGs directly (`host-live-console`, `host-create-basics`), and web-ui's
device-frame stories read seven; those files stay until their readers move.

`generic-tablet` (1194×834) and `desktop-browser` (1440×900) are unframed
too: the PNG is the screen alone, and the website draws the frame in CSS
(`CatchDeviceFrame` kind `tablet`, or kind `browser`). The Flutter render uses
`CaptureDevice.genericTablet` and `CaptureDevice.desktopBrowser` (the same
screens and safe areas; neither draws the phone status bar), and
`frame_device_capture.dart` passes their native 2x screens through unframed.

Marketing styling imports the shared React web token layer from
`packages/web-config/styles/catch-web.css`; the generated token CSS itself is
owned by `node tool/design_tokens.mjs`.

### Fragment captures

A fragment is one real widget cut out of another app capture's screen, such
as the Chatty pod card from the pace-pods screen. A playbook hero floats up to
three over its own screenshot (`fragments` in the hero section, which replaced
the hand-typed `chip` card on 21 Nov 2026: a drawn card's numbers disagreed
with the screen beside it). Its manifest record has device `fragment-phone`
and `fragmentOf`, the id of the `generic-phone` app capture it is cut from.

Its catalog entry (`entries/<catalog id>.dart`, as for any marketing capture)
reuses that screen entry's `builder` and `providerOverrides` and names the
widget with `fragment: CaptureFragment(find: ...)`; the exporter refuses an
entry that does neither, so a fragment always shows the screen's own synthetic
data. `CaptureDevice.fragmentPhone` is the generic phone's screen, safe areas
and status bar, so the widget lays out exactly as in the screen capture. The
runner scrolls the widget into view only if it is below the fold, then crops
the 2x PNG to the widget's box (plus any `padding` of screen ground) and fails
if the widget is not wholly on screen. It writes where the crop sits on the
screen (`x`, `y`, `width`, `height` as shares of 0 to 1) beside the PNG; the
exporter copies the crop to `sourcePath` (there is no frame) and records that
rect in its provenance, checked against the PNG's size. A fragment renders in
its screen's process (see CI Behavior), so it costs its own test, not a whole
render.

A fragment's size follows its widget, so provenance accepts any PNG within the
screen (`captureSizeProblem` in `capture_devices.mjs`) and the website record
takes `width` and `height` from the PNG, adding `fragmentOf` and
`screenRect` (the rect from its provenance). The hero lifts each cut-out in
place: over the spot it was cut from on the phone frame's screen box, a little
larger and raised, so nothing shows twice. A playbook page test keeps every
hero's cut-outs clear of the screen header and of each other, and keeps the two
shown below 840px from straddling the band's crop. A fragment is active or paused, never pending: there is no
placeholder of an unknown size. The playbook renderer shows a hero's
fragments only when their `fragmentOf` is the hero's own capture slot.

## Website Safari Captures

A `web-capture` record names `story.file`, `story.id`, the website `routeId`
and the displayed `address` (`joinoutmore.com`) instead of an app `fixtureKey`.
It uses the same manifest slots, PNG size, sync and artifact-import protocol.
The one slot, `guest-join-phone`, shows the synthetic Mumbai event's guest
check-in story. No page lists it today.

`tool/marketing/lib/web_capture_render.mjs` serves a built website Storybook on
loopback and opens the named story in Playwright WebKit on macOS. It verifies
that the built story came from the declared file, uses the iPhone 17 Pro
descriptor (the screen `generic-phone` shares) with a viewport of the screen
less the status bar (402×812 for `generic-phone`) at DPR 3, light mode, reduced motion,
`Asia/Kolkata` time and `en-IN` locale, and waits for fonts and images. The
renderer composes a clean Safari status bar (filling the device's top safe
area) and address bar at 2x and passes the result to the frame tool, which
passes the unframed screen through. This is a rendered synthetic story, not proof
of an authenticated flow or availability on the live website.

`web_capture_inputs.mjs` follows the story and Storybook configuration through
TypeScript/JavaScript imports, workspace exports, JSON, CSS imports, fonts and
public assets. It hashes renderer files, resolved imported-package and
Playwright versions, the Dart framing package and toolchain pins. The web
recipe fields are `id`, `kind`, `status`, `device`, `story`, `address` and
`sourcePath`; captions, alt text, destination pages and `routeId` do not
invalidate a render. Provenance records the story id as `captureId`,
`kind: web-capture` and `platform: ios-safari`, with the same native-font and
image/input hashes used for validation.

A web capture can't read `website/src/generated/hostListings.json` or
`hostListings.demo.json`. The production marketing build replaces them with
its Firestore snapshot before `import_hosted_captures.mjs --check-dist` checks
each capture's inputs again, so the closure refuses them and names the import
chain. Stories read the demo world through `stories/fixtures/demoWorld.ts`; its
listing projection lives in `demoWorldListing.ts`.

When any capture needs rendering and the manifest includes a web capture,
the Linux plan sets `web_render=true`. A separate Linux job builds Storybook;
the Mac producer downloads it and installs only the source-pinned Playwright
and WebKit. A native-font change on the Mac can invalidate a web capture that
looked current to the Linux planner, so tooling is prepared even for an
initially app-only render plan. Fully reusable bundles need neither Storybook
nor Playwright. A render receipt records the Playwright version and Storybook
index hash only when it renders a web capture.

## CI Behavior

Capture provenance is checked where images get published, not on app pull
requests. App source changes all the time, so the images tracked in Git are
expected to be behind it and `--check` fails on them. Tool CI checks the
authored manifest, the catalog mapping and the design context, which need no
images. In the merge queue, app render inputs (the app components' Dart sources,
tests, assets, tokens, generated l10n and Flutter contracts, and package
manifests) and website, capture-tool and capture-image changes select the
producer. There it plans on Linux and reuses an earlier render of the same
inputs when one exists. When one does not, it leaves the render out, and the
marketing lane builds with the tracked images. The Mac renders only for a
website release (the train's "CI website validation" run of the commit it is
about to publish), for a run of `ci.yml` by hand with `full` and `mac`, and for
this pipeline's own workflows. The release then imports those images; it never
publishes stale ones.

`node tool/marketing/export_app_screenshots.mjs --check` and
`node tool/marketing/sync_website_media.mjs --check` run in the producer, after
any rendering. Pending captures pass only if their placeholders exist and the generated
website manifest is current. Active captures fail if the source image is missing, is not a
PNG of its device's size (804×1748 for `generic-phone`), lacks canonical render provenance, has changed
image bytes or capture inputs, or differs from its website copy. The generated
website manifest must also be current. Both sync commands run the exporter
check before copying or accepting any active image. Every consumer that
publishes imports through `import_hosted_captures.mjs --import`, which applies
the same per-image check to the bundle and refuses images whose capture inputs
changed.

The exporter embeds one `caPt` ancillary chunk in each PNG. For app
captures it records
the catalog id, fixture key, native iOS recipe/font hash, source revision, PNG
byte hash, and capture input hash. For an app capture it also records the
list of files the hash covers (`inputFiles`, deflated), so a later check
rehashes exactly those files with no Flutter. The list comes from the render
itself: the exporter renders each app capture alone with
`flutter test --coverage`, and only a complete, successful render of that
capture writes it. A fragment capture renders in its screen's process instead
(the screen, when selected, then its fragments, on the screen's device): that
family shares one list, a superset of each member's. An unframed screen
(`generic-phone`, `generic-tablet`, `desktop-browser`) is copied from the
render with no `dart run` framing step; only `iphone-17-pro` is still framed.
Solo renders pass the capture id in the environment rather
than as a define, so they share one compiled test. It holds:

- the shared harness files: the capture runner and test config,
  `ScreenCaptureEntry`, the framing and export tools, package manifests/lock
  and pinned toolchain configuration;
- every file under `packages/catch_tokens/lib` and `packages/platform/lib/theme`,
  because tokens and the theme style every screen, mostly through constants;
- the capture's entry file, `entries/<catalog id>.dart` in its catalog half
  (`apps/consumer/test/ui_captures/catalog/` for guest and shared-page captures,
  `apps/host/test/ui_captures/` for Host captures);
- every Dart file with an executed line in that render, except the catalog
  index. Lines of a `const` constructor declaration (head, asserts,
  initializer list) do not count: the JIT evaluates those when it compiles
  code that names a widget (the router's route table names every screen)
  without building it;
- files that never execute but hold constants, enums or types that executed
  code reads: a direct import of an executed file (or of a harness Dart file),
  or a file it re-exports, is listed when a top-level name it declares appears
  in that importing file. Listing every re-exported file instead would add
  whole barrels (`catch_ui.dart` re-exports 332 files);
- the data files any listed Dart file names by literal repo path, such as
  `tool/demo/demo_seed/scenarios/host-marketing-india.json`. A computed data
  path (one with `$`) fails, because the hash could not see which file it
  reads;
- the persona catalogs under `tool/demo/demo_seed/personas/` that define a
  `personaId` cast by one of those scenario files. Scenarios cast people by
  id, not path, so the list follows each id to every catalog that defines it.
  An id no catalog defines fails.

The hash also covers the recipe version (`INPUT_RECIPE` in
`capture_provenance.mjs`) and every declared asset/font as the tree holds it
now, so adding an asset stales every app capture. Checks fail closed: a PNG
with no recorded list, an older provenance format or recipe, an unreadable or
incomplete list (the harness roots and entry file must be in it), or a listed
file that no longer exists is stale and renders again.

The localizations (`packages/l10n/lib/generated/`) are build output that git
ignores (component graph entry `flutter.l10n`, `tracked: false`). The jobs that
validate a capture run Node only and can't regenerate them, so the list
records that generator's declared inputs in `tool/harness/component_graph.json`
(the template ARB, `l10n.yaml` and the toolchain pin among them) in their place.
A copy edit stales a capture just as an edit to the generated file did.

Known gap: a constant read only by another constant, where neither file
executes and the second is not named by an executed file that imports it (a
multi-hop const chain), is not in the list, so changing it does not stale the
capture. The weekly compare-only render reports any drift this causes.

The catalog index (`screen_capture_catalog.dart`, or `host_capture_catalog.dart`
for Host captures) is not an input. It lists
the review-only captures and maps each marketing id to its entry file in
`marketingScreenCaptures`, which the runner reads lazily, so a marketing
render never evaluates another capture's fixtures. Because the index is not
hashed, the exporter checks that each manifest capture's catalog entry is the
only entry in `entries/<catalog id>.dart` and that the index imports that
file and maps the id to its entry. Fixtures shared by several marketing
entries live in `catalog/shared/`, and only the entries that import a shared
file depend on it.

Of the capture's manifest entry, only its
render fields enter the hash: `id`, `status`, `device`, `fixtureKey` and
`sourcePath`. Every other field, known or new (website copy, destinations,
pages, scenario pointers, facts, disclosure), is presentation and never
invalidates a render; scenario data enters through its JSON files.
Production screens import each other for navigation and the two app routers
(`apps/consumer/lib/routing/consumer_router.dart`, `apps/host/lib/routing/host_router.dart`) import
every screen, so static import closures
cover much of `lib/`; recording what a render executed is what keeps one
screen's widget change from staling the others. No machine-specific font path
or font bytes are distributed.

Capture production starts on Linux. The plan job (`export_hosted_captures.mjs
--plan`) asks the source's own exporter which captures are stale, then looks for
earlier renders of the same inputs in the newest capture bundles that this
repository's producers uploaded: `ci.yml`, `marketing-website.yml` and
`marketing-captures.yml` runs from any event (same-repository pull requests,
merge queue, main, nightly, manual), at most 20 bundles. Fork pull requests and
runs whose workflow id does not match their path are refused. A bundle PNG
becomes a seed only when the source's `--plan --inputs-only` accepts it and
every seed shares one native font. The render commit need not be an ancestor of
the source (owner decision, 12 Nov 2026): the exact input fingerprint replaces
the ancestry rule, so a render from a squash-merged pull request is reused on
main and in the merge queue. If nothing is stale, the Linux reuse job packages
those PNGs with no Flutter, no font and no macOS runner. Otherwise the macOS
render job renders what is stale and reuses the rest, checking each seed's font
against its own. Linux cannot see the macOS font or runner image, so when
`ci.yml` runs by hand with `full` and `mac`, a one-step macOS job
(`native_probe`) hashes `/System/Library/Fonts/SFNS.ttf` and reads the runner's
`ImageVersion`. Each PNG records the runner image it was rendered on
(`runnerImage`) next to its font hash. That run renders everything only when a
reused PNG's font or runner image differs from the probe's, or either is
unknown; otherwise it plans like any other run. Both producers publish the same
bundle and binding; neither trusts the plan, and both verify every seed as they
verify a committed PNG. Required Marketing validation imports its immutable
artifact before dependency setup, checks and builds. Tools imports nothing and
starts no producer; any website build or Storybook check it runs uses the
tracked images. Missing or invalid bindings fail a marketing build or release
before it starts; old tracked images cannot substitute for a missing artifact.

The importer checks the artifact ID, digest, repository, canonical workflow,
source/controller commits, run and current attempt, then the bounded ZIP,
authored manifest, receipt and every image/input/copy hash before replacing any
output. It retains the verified ZIP in ignored build output. Routine source changes
need no generated screenshot commit. Automatic export does not update or accept
regression goldens, approve visual changes, or establish live feature availability.

The website release reads these captures from CI's run of the commit it
releases. The Marketing Website workflow renders its own when someone runs it. Manual
review/export remains available below. Never manually stamp old PNGs.

### Weekly drift check

`.github/workflows/marketing-captures-drift.yml` runs every Monday (and on
demand) and never republishes. A Linux job finds the app capture PNGs main
would reuse (`compare_capture_drift.mjs --plan`, the same planner), and a
macOS job renders those captures afresh and compares the image hash each
provenance records (`--compare`). Any difference fails the run, names the
captures in the job summary and annotations, says whether the recorded inputs
were the same (a missed input, such as a multi-hop const chain), and keeps
both images for 14 days. Captures with no reusable render, or whose reused
render used another native font, are listed as not compared. Web captures
are not included: their inputs are a static import closure, without the
recorded-input gap.

## Link-Preview Cards

`website/scripts/renderPreviewCards.mjs --update` renders the 1200×630
`og:image` cards in `website/public/assets/og/` with Playwright from the site's
own Archivo font, light colour tokens, the Catch and Catch Host splash marks,
page copy from `website/src/content/meta.json` and, for the Host cards, an app
capture from this pipeline. Every card keeps its words and capture inside the
centre 630px square, because WhatsApp crops small previews to it. The home
card lists the event formats from
`src/content/consumerHome.ts` instead of a capture. It writes
`website/src/content/previewCards.json` with each card's path, alt text and
input hash. `src/server/previewCards.ts` maps `/` and `/explore/` to the home
card; `/host/`, `/host/apply/`, `/claim/` (claim lookups included),
`/organizers/` and `/f/` to their own cards; and every other page to the brand
card. Page metadata and the private-link shell use that map, with the
hash prefix as a `?v=` query so chat apps refetch a re-rendered card.

Organiser and event pages draw their own card per request instead.
`app/og/[...path]/route.ts` serves `/og/<page path>card.png`, and
`src/server/generatedPreviewCardResponse.ts` resolves that page with
`resolvePublicRoute`, the same reads the page makes. `generatedPreviewCards.ts`
takes the words only from that public record: for an event its title, date,
location, price and organiser; for an organiser its name, city and activity.
An event's published photo is drawn under an ink scrim. Every other card uses
its activity's accent-to-deep ground from the colour tokens. Organiser records
carry no public image yet, so organiser cards always use the ground. Anything
that is not a published organiser or event, including every private link,
redirects to the brand card, and the proxy serves `/og/` only on Catch hosts.
The page's `og:image` adds `?v=` from a hash of everything drawn. The current
version is cached for an hour at the CDN, so a withdrawn event's card can
outlive it by up to an hour; an older version is cached for five minutes.

`--update` also writes the wordmark for dark grounds and IBM Plex Mono into
`public/assets/og/generated/`, beside two static Archivo instances cut with
fontTools because satori cannot draw variable fonts (the commands are in the
script). `previewCards.json` records the activity grounds and colours from the
tokens. `--check` fails when the tokens, wordmark or fonts change without a
re-run, and when the Archivo variable font changes without re-cutting the
instances.

`--check` runs in the website `pretypecheck` without a browser. It fails when a
card's copy, tokens, font, wordmark or renderer changed since it was rendered.
Re-render after editing those page titles or descriptions. Captures are hashed
by id only, because CI re-imports their bytes; re-rendering picks up the newest
capture.

## Imagery Audit

`tool/marketing/audit_website_imagery.mjs` finds the places on public pages
that should carry imagery but draw a colour block, a pattern or empty space.
Start the website (`npm --prefix website run dev -- --port 5311`),
then run:

```sh
node tool/marketing/audit_website_imagery.mjs --base-url http://127.0.0.1:5311
```

It opens every static and content route in `design/website/routes.json` (the
playbook families expanded through their page ids) at 390×844 and 1440×900.
A block is flagged when it covers at least 4% of the phone viewport or 2.5% of
the desktop one, paints its own colour, gradient or pattern (or is an empty
reserved box), has no img, video, canvas, photo background or labelled SVG
over more than 12% of it, and keeps an empty strip of at least 35% of its
area and 80px on the short side. Only the innermost flagged block is kept, so
an empty art slot wins over the card and section around it. The report
(`candidates.json`, `summary.md` and a cropped PNG per block) goes to ignored
`build/website-imagery-audit/`.

It is a finder, not a gate: it also flags text tiles with a short line of
copy, so a person classifies each block. City, organiser and event pages
depend on read-model data; pass them with `--extra-paths` when the local
data has them.

## Fixture Boundary

Host slots use the named `host-marketing-india.json` scenario through the existing
`SalesDemoHostScenarioFixture` reader and synthetic builders. The shared
`host-demo.json` NYC seed world and persona projection remain independent.
The named scenario has no `seedWorld` configuration and is display-only capture
input: fictional Evening Club in Mumbai, Saturday Trivia Social at Harbour
Room, free INR 0 registration with open capacity 30, and one event id across
setup, Today, live, and recap. Planning is 0 booked/0 checked in; Today is 24/0;
live and follow-up are 24/18, with no waitlist. Recap has no fabricated scorecard
or reviews. The existing Host Today catalog entry has its own canonical slot.
The two report slots are the exception to the free night: they show the same
event with tickets at ₹499 (`marketing_host_report_data.dart`), so Ticket sales
is the 24 bookings' ₹11,976 rather than a dash.

The scenario explicitly records 17 October 2026, 18:30–20:30 Asia/Kolkata and
civil phase clocks: planning 16 October 12:00, Today 17 October 16:00,
live 17 October 19:00 and follow-up 18 October 10:00, all Asia/Kolkata. Production draft restore consumes local civil fields,
so the fixture constructs those fields in the capture process's local
representation instead of converting a UTC epoch. The focused restore test is
run under UTC, America/Los_Angeles and Asia/Kolkata. These values are never
submitted to a backend. The production fixed Pub quiz activity selects a team playbook, so this host-led
story uses the existing custom activity control labelled Trivia social with
`hostLedProgram`. The Guide selects the existing welcome and safety
modules, alongside mandatory platform modules (including attendance, guest
help, feedback and analytics); compatibility, reveal and
automated assignments are not selected. Production price/capacity/admission
controls remain visible without retouching.

These are draft synthetic render assets. Source support for free/open mode and
passing source tests does not establish the exact target build's route, flags,
backend configuration or public/store availability. Publication remains an
owner decision after target-build verification. `active` describes the local
media pipeline, not approval of a product availability claim.

## Rendering And Review

The implemented exporter maps manifest fixture keys to production screen builders
in `entries/` (one file per marketing capture, named by catalog id). The
catalog has two halves: guest and shared-page captures in
`apps/consumer/test/ui_captures/catalog/`, and Host captures in `apps/host/test/ui_captures/`.
Review-only captures stay in each half's index,
`screen_capture_catalog.dart` or `host_capture_catalog.dart`. To add a
marketing capture, add its entry file to the half whose code it renders,
import it in that half's index and map its id in `marketingScreenCaptures`.
The export-only runner tests (`capture_runner_test.dart` and
`host/host_capture_runner_test.dart`) render those widgets using synthetic
fixtures; they do not compare or update golden baselines. `run_captures.mjs`
picks the runner whose half declares each id.

```sh
node tool/marketing/export_app_screenshots.mjs --list
node tool/marketing/export_app_screenshots.mjs --update --ids member-event-discovery
node tool/marketing/sync_website_media.mjs --update
node tool/marketing/sync_website_media.mjs --check
```

Select ids from `--list`. Review the generated source PNGs before sync. Rendering
and syncing local assets does not publish the website.

The iPhone export renders at the final frame's 2x pixel ratio with explicit iOS
widget behavior. It loads the local macOS system font by default; another host
must provide `--sf-font <path>` to an available native iOS font. Font files stay
local and are never copied into website assets. Generic review captures can
choose `--platform ios --sf-font <path>` via `tool/ui_capture/run_captures.mjs`;
without those options they retain the deterministic test platform/font setup.
An iPhone device geometry alone does not establish iOS typography.

Design rules govern the implementation. Fresh rendered review validates the
result; a reviewed golden baseline then records it for regression detection.
An existing golden is not authority for spacing, typography, or an invalid
configuration. Product exports reuse production widgets and fixtures, without
requiring the UI to match an old image. Keep export, review, baseline updates,
and website sync as distinct explicit operations.

The six create-event slots are views of the current three-step production
wizard: Basics, schedule and meeting-location views within When & where, booking
policy and expanded guide views within Booking & live guide, plus the final
review summary.
They are not six wizard steps. Location scrolls to `WhereStep`; Guide opens the
production customization disclosure. Catalog ids and website slot ids remain
stable so existing consumers keep their coverage.

### No error states

A capture whose fixture misses a provider override still renders: the screen
catches the failed read and draws the app's error state. That reached the live
site in December 2026, so every marketing capture is now refused when its
screen shows one. `capture_health.dart` looks for the error widgets and for any
failed read a screen has put into words, and the failure names the providers
to answer. It runs twice: in the render itself, so an export with such a
picture stops before anything is published, and in
`marketing_captures_health_test.dart` in both apps, which draws every
marketing capture on the pull request that broke it. Review-only captures may
still show error states on purpose.

On Linux, `node tool/ui_capture/run_captures.mjs --ids <id> --platform ios
--device generic-phone` draws a marketing capture for a look. The font differs
and stars draw as boxes, so it is never the published picture.

## Hosted Export (CAT159 Enabling Slice)

`.github/workflows/marketing-captures.yml` plans on `ubuntu-24.04` (the only job
that may read Actions), then either renders with the canonical exporter on a
standard GitHub-hosted `macos-26` runner, with repository-pinned Flutter and Node
and the runner's local SFNS font, or reuses on `ubuntu-24.04`. Producer jobs
are named "Render and validate canonical iPhone captures" and "Reuse validated
canonical iPhone captures"; exactly one runs and the other is skipped. Manual dispatch accepts only a full
lowercase 40-character source commit SHA from this repository. Applying
`capture:requested` to an open same-repository PR into `main` selects that
label event's exact PR head SHA. The source is checked out separately from
the immutable exporter/controller commit. Source and exporter
toolchain pins must match; dependency resolution enforces the source lockfile.
A clean source checkout and an active manifest of 1 to 160 canonical slots are
required; the manifest alone sets the count.

Execution prerequisite: integrate the workflow and request validator through
the existing owner-controlled queue first. Manual dispatch requires the workflow
on the default branch. A label request requires the new controller on the event's
base commit and a mergeable PR; GitHub does not run `pull_request` workflows for
merge conflicts. A draft source fix does not establish hosted rendering success.
After integration, either apply the capture label with the authorized GitHub
connector or dispatch manually:

```sh
gh workflow run marketing-captures.yml --ref main -f source_sha=<full-source-sha>
```

For a label request, checkout and receipt `workflowSha` identify the event's
base commit, which owns the executed exporter/controller. The workflow
definition still comes from GitHub's PR merge ref; `workflowDefinitionSha`
records its separate commit and `request.eventSha` records the event merge SHA.
For this explicit label mode the source is the PR head, never the synthetic
merge. Automatic CI calls instead bind both source and controller to the actual
tested event SHA, including a PR merge commit. GitHub's API run head remains the
PR head in that case; `runHeadSha` records it separately and the importer verifies
its parent relationship to the tested merge. The request
validator repeats the label/open/main/same-repository checks, binds environment
values to event JSON and verifies actual controller HEAD before source checkout.
See [GitHub's PR event semantics](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request).

For the label entrypoint, only the exact `labeled` request starts a capture.
Unrelated labels, forks and closed PRs do not grant a request. Verify the published
product head before labeling and compare it again before artifact handoff.
After a new source head or an intentional retry, remove and reapply the label
to request a new run. Eligible jobs share a concurrency key by source SHA across
both trigger modes, preventing simultaneous duplicate renders; unrelated label
events do not enter that queue. Completed runs are not a durable deduplication
cache. `capture:requested` does not start CI, satisfy Required CI or change
merge/deployment authority.

Use the currently published exact head of each product PR; short SHAs and local
unpublished Programs commits cannot be dispatched. The job runs the manifest's
canonical catalog entries through the real iOS/SF Flutter capture path, frames
their light marketing exports, regenerates design context, syncs website
copies, then runs the existing provenance, input freshness, framing and
copy-byte checks. A per-capture plan reuses only byte-verified PNGs whose full
render-input fingerprint and native font match. Reused PNGs keep their original
render SHA, which need not be an ancestor of the selected source; they are
never restamped. Only invalidated outputs are removed before rendering. A render/check
failure prevents artifact upload; there is no stale image fallback. Older source
exporters without this protocol retain the full-render behavior.

`--plan --sf-font <path>` prints render/reuse reasons, and `--plan --inputs-only`
judges inputs without the native font; `--update-stale` renders
only invalidated selections. `--update` still forces rendering for intentional
review. Source dependency changes, new assets, font changes, missing or corrupt
PNGs all invalidate reuse. Reusing a valid source can repair a missing or stale
website copy without rerendering.

The 30-day immutable artifact (kept that long so later plans can reuse its
PNGs) is named
`canonical-marketing-<source-sha>-<run-id>-<attempt>`. It contains exactly the
manifest's framed source PNGs, their website copies, the authored capture manifest,
website manifest, design context, and `capture-receipt.json`. The receipt
records per-file hashes/sizes, embedded PNG provenance, exact source SHA/tree,
controller and workflow-definition SHAs, validated trigger request, helper hash,
toolchain/runner identity and run/attempt URL. Receipt version 2 additionally
records each capture's `rendered`/`reused` disposition and `verifiedSourceSha`,
and the export `mode`: `render`, which pins Flutter, or `reuse`, which records
no renderer (the Flutter pin is already a render input) and contains only
reused captures.
For reuse, the PNG's `sourceRevision` identifies the original render and must not
be relabeled as the current render source. Consumers must verify the selected
source receipt, original provenance, full input validation and byte inventory;
they must not assume every image was newly rendered.
The job summary records the upload's artifact ID, digest and download URL;
retain that identity together with the receipt when reviewing or handing off.
SF font bytes, dependency caches and arbitrary checkout files are excluded.

Tracked changes outside the declared media/design outputs fail packaging,
including source and golden baseline changes. Automatic reusable calls expose
`capture_binding` with immutable artifact/source/run identity; they do not start
CI or grant merge/deployment authority. The producer and consumers preserve
existing regression checks. Export alone does not publish a website or prove
product/backend availability.

The route inventory and the widget inventory are not committed: every check
that reads one derives it from live source. A new route still requires its
authored coverage decision.
