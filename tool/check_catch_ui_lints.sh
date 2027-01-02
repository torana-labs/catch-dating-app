#!/usr/bin/env bash
set -euo pipefail

# NOTE: this script verifies that the Catch UI *lint rules fire* — it seeds
# deliberately-violating fixtures below and asserts they are reported. It does
# NOT analyse lib/. To check whether your own code is clean, run the gate CI
# uses: `node tool/ci/check_flutter_workspace_analysis.mjs`.

probe_parent="tool/catch_ui_lints_probe"
mkdir -p "$probe_parent"
# Sweep residue from runs that died before their EXIT trap could fire (SIGKILL,
# a crashed shell, an interrupted agent). Left in place these are violating
# Dart files inside the tree, so the next `dart analyze` reports this script's
# own fixtures as findings in your code.
rm -rf "${probe_parent:?}"/run.*
# The one fixture that is really under apps/host/lib, not standing for it. Ignored
# by Git, and swept the same way.
real_app_probe_root="apps/host/lib/catch_ui_lints_probe"
rm -rf "$real_app_probe_root"
probe_root="$(mktemp -d "$probe_parent/run.XXXXXX")"
probe_path="$probe_root/lib/events/presentation/widgets/event_detail_lint_probe.dart"
probe_number=0
probe_manifest="$probe_root/expectations.tsv"
dart_bin="${DART_BIN:-dart}"
generated_probe_path="packages/catch_ui_lints/probes/catch_ui_lint_probes.dart"

node tool/design/build_lint_enforcement_tables.mjs --check

sizing_rule_source="packages/catch_ui_lints/lib/src/catch_ui_rules.dart"
if ! grep -Fq "'/lib/design_fixtures/'" "$sizing_rule_source"; then
  echo "Catch UI sizing enforcement must exclude the canonical design fixture catalog." >&2
  exit 1
fi
if grep -Fq "'/lib/labs/'" "$sizing_rule_source"; then
  echo "Catch UI sizing enforcement still references the retired product labs path." >&2
  exit 1
fi
if grep -Fq "explore_concept" "$sizing_rule_source"; then
  echo "Catch UI sizing enforcement still references the retired Explore concept path." >&2
  exit 1
fi
if grep -Fq "'/generated/'" "$sizing_rule_source"; then
  echo "Catch UI enforcement must not exempt every source directory named generated." >&2
  exit 1
fi

# Rules scope owners and exemptions to exact files by path suffix. A renamed or
# deleted file leaves a dead entry behind, which silently stops enforcing (or
# exempting) anything, so every exact file a rule names must still exist.
rule_file_suffixes="$(grep -ohE "'/(lib|packages|apps|widgetbook|test)/[A-Za-z0-9_/.]+[.]dart'" \
  packages/catch_ui_lints/lib/src/*.dart | tr -d "'" | sort -u)"
if [[ -z "$rule_file_suffixes" ]]; then
  echo "Catch UI enforcement names no exact files; the path pattern in this check is stale." >&2
  exit 1
fi
tracked_dart_files="$(git ls-files '*.dart' | sed 's#^#/#')"
dead_rule_files=""
while IFS= read -r suffix; do
  grep -Fq -- "$suffix" <<< "$tracked_dart_files" ||
    dead_rule_files+="  $suffix"$'\n'
done <<< "$rule_file_suffixes"
if [[ -n "$dead_rule_files" ]]; then
  printf 'Catch UI enforcement names files that no longer exist:\n%s' "$dead_rule_files" >&2
  exit 1
fi

cleanup() {
  rm -rf "$probe_root" "$real_app_probe_root"
}
trap cleanup EXIT
trap 'cleanup; exit 130' HUP INT TERM

# Keep each fixture in its own library while preserving path-based ownership.
# Assertions below are recorded per file, then checked after one analyzer run.
stage_probe() {
  local name="$1"
  probe_number=$((probe_number + 1))
  current_probe_file="$probe_root/$probe_number/${probe_path#"$probe_root"/}"
  mkdir -p "$(dirname "$current_probe_file")"
  cat >"$current_probe_file"
  printf '%s\tcase\t%s\t0\n' "$current_probe_file" "$name" >> "$probe_manifest"
}

expect_code_count() {
  local name="$1" code="$2" minimum="$3"
  printf '%s\tmin\t%s\t%s\n' "$current_probe_file" "$code" "$minimum" >> "$probe_manifest"
}

expect_probe() {
  printf '%s\t%s\t%s\t%s\n' "$current_probe_file" "$1" "${2:--}" "${3:-0}" >> "$probe_manifest"
}

stage_probe "seeded violation corpus" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/catch_ui.dart' as spacing;
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

// sizing:allow: seeded allow debt

const double _probeCardHeight = 120;
const _probeScreenPadding = EdgeInsets.fromLTRB(
  CatchSpacing.screenPx,
  CatchSpacing.s4,
  CatchSpacing.screenPx,
  CatchSpacing.s6,
);

abstract final class Sizes {
  static const double p12 = 12;
}

final eventRepositoryProvider = Provider<int>((ref) => 1);
final eventAsyncProvider = FutureProvider<int>((ref) async => 1);

class CatchUiLintProbe extends StatelessWidget {
  const CatchUiLintProbe({super.key});

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.getFont('Roboto');
    final rawVoice = CatchFonts.voice(fontSize: 16, height: 1.2);
    return Column(
      children: [
        const _ProbeSection(),
        const SizedBox(height: 12),
        const _ProbeSection(),
        const SizedBox(height: _probeCardHeight),
        const Icon(Icons.add, size: 24),
        const SizedBox(height: CatchSpacing.s3 + 2),
        const SizedBox(height: spacing.CatchSpacing.s3 + 2),
        const SizedBox(height: Sizes.p12),
        const Padding(
          padding: EdgeInsets.fromLTRB(
            CatchSpacing.s5,
            CatchSpacing.s4,
            CatchSpacing.s5,
            CatchSpacing.s6,
          ),
          child: SizedBox.shrink(),
        ),
        const Chip(label: Text('raw')),
        TextButton(onPressed: null, child: const Text('raw')),
        const IconButton(onPressed: null, icon: Icon(Icons.close)),
        Image.asset('assets/branding/catch_icon.png'),
        const CircularProgressIndicator(strokeWidth: 1),
        const CatchLoadingIndicator(strokeWidth: 1),
        const Divider(thickness: 1),
        const Card(
          child: Card(child: SizedBox.shrink()),
        ),
        const CatchAvatar(
          size: GeneratedCatchSizeTokens.controlSm,
          borderWidth: 1,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.fromBorderSide(
              const CatchBorderSpec(
                role: CatchBorderRole.boundary,
                color: Colors.transparent,
                width: 1,
              ).side,
            ),
          ),
        ),
        const ColoredBox(color: Color(0xFFFF0000), child: SizedBox.shrink()),
        const ColoredBox(
          color: Color.fromARGB(255, 255, 0, 0),
          child: SizedBox.shrink(),
        ),
        const ColoredBox(
          color: Color.fromRGBO(255, 0, 0, 1),
          child: SizedBox.shrink(),
        ),
        const ColoredBox(color: Colors.red, child: SizedBox.shrink()),
        const ColoredBox(
          color: CupertinoColors.systemBlue,
          child: SizedBox.shrink(),
        ),
        const Text(
          'raw',
          style: TextStyle(
            fontFamily: 'Archivo',
            fontSize: 18,
            letterSpacing: 1,
          ),
        ),
        Text('raw', style: GoogleFonts.roboto(fontSize: 18)),
        Text('raw', style: style),
        Text('raw', style: rawVoice),
        Text('raw', style: CatchTextStyles.bodyM(context)),
        Image.network('https://example.com/probe.png'),
        const Padding(
          padding: _probeScreenPadding,
          child: SizedBox.shrink(),
        ),
        const CatchField.read(title: 'Outside section'),
        // A type name is not a composition boundary.
        const _ProbeFormSchemaWrapper(
          child: CatchField.read(title: 'Name-only boundary'),
        ),
        const CatchFieldGeometryScope(
          gutterOwnership: CatchFieldGeometryScopeMode.container,
          child: SizedBox.shrink(),
        ),
        CatchFieldInteractionPlaneScope.fromPadding(
          context: context,
          padding: EdgeInsets.all(16),
          child: SizedBox.shrink(),
        ),
        const CatchFieldLanes.single(
          gutterOwnership: CatchFieldGeometryScopeMode.container,
          child: CatchField.read(title: 'Feature-owned gutter'),
        ),
        const CatchSection(
          children: [CatchField.read(title: 'Field divider', divider: true)],
        ),
        const Center(child: Text('Failed to load')),
        Scaffold(
          bottomNavigationBar: const NavigationBar(destinations: []),
          body: const SizedBox.shrink(),
        ),
        Opacity(opacity: 0.5, child: const SizedBox.shrink()),
        AnimatedOpacity(
          opacity: 0.5,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeIn,
          child: const SizedBox.shrink(),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            return constraints.maxWidth > 640
                ? const SizedBox.shrink()
                : const SizedBox.shrink();
          },
        ),
        Container(
          decoration: BoxDecoration(
            border: Border.all(width: 1),
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(color: Colors.black, blurRadius: 12),
            ],
          ),
          child: const SizedBox.shrink(),
        ),
        const CatchSection(
          children: [CatchField.read(title: 'Flat field inside one section')],
        ),
        const CatchField(title: 'Legacy field'),
        _buildHeader(),
        const _ProviderProbe(),
      ],
    );
  }

  Widget _buildHeader() => const SizedBox.shrink();
}

class _ProviderProbe extends ConsumerWidget {
  const _ProviderProbe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CatchTokens tokens = CatchTokens.of(context);
    final repositoryValue = ref.watch(eventRepositoryProvider);
    final asyncValue = ref.watch(eventAsyncProvider);
    return Column(
      children: [
        Text(
          '${asyncValue.when(data: (value) => value, loading: () => 0)}'
          '$repositoryValue',
          style: CatchTextStyles.supporting(context, color: tokens.ink),
        ),
        CatchAsyncBoundary<int>(
          value: asyncValue,
          builder: (_, value) => Text('$value'),
        ),
        const CatchErrorState(title: 'Unavailable', message: 'Try elsewhere.'),
        CatchLocalizedErrorState(StateError('Unavailable')),
        CatchLocalizedErrorScaffold(StateError('Unavailable')),
      ],
    );
  }
}

class _ProbeFormSchemaWrapper extends StatelessWidget {
  const _ProbeFormSchemaWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class _ProbeSection extends StatelessWidget {
  const _ProbeSection();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART

expect_probe nonzero

expect_code_count "seeded violation corpus" "catch_no_raw_ui_spacing" 1
expect_code_count "seeded violation corpus" "catch_use_section_list" 1
expect_code_count "seeded violation corpus" "catch_no_token_arithmetic" 1
expect_code_count "seeded violation corpus" "catch_prefer_semantic_insets" 1
expect_code_count "seeded violation corpus" "catch_no_raw_material_control" 1
expect_code_count "seeded violation corpus" "catch_no_raw_button_control" 1
expect_code_count "seeded violation corpus" "catch_no_widget_returning_method" 1
expect_code_count "seeded violation corpus" "catch_no_raw_color" 5
expect_code_count "seeded violation corpus" "catch_no_raw_text_style" 1
expect_code_count "seeded violation corpus" "catch_no_raw_font_drift" 3
expect_code_count "seeded violation corpus" "catch_no_direct_font_builder" 1
expect_code_count "seeded violation corpus" "catch_no_raw_letter_spacing" 1
expect_code_count "seeded violation corpus" "catch_no_raw_radius" 1
expect_code_count "seeded violation corpus" "catch_no_raw_content_dimension" 1
expect_code_count "seeded violation corpus" "catch_no_local_design_constant" 1
expect_code_count "seeded violation corpus" "catch_no_raw_icon_source" 1
expect_code_count "seeded violation corpus" "catch_no_raw_icon_size" 1
expect_code_count "seeded violation corpus" "catch_no_raw_alpha" 1
expect_code_count "seeded violation corpus" "catch_no_raw_shadow" 1
expect_code_count "seeded violation corpus" "catch_no_raw_motion" 1
expect_code_count "seeded violation corpus" "catch_no_raw_breakpoint" 1
expect_code_count "seeded violation corpus" "catch_no_raw_surface_shell" 1
expect_code_count "seeded violation corpus" "catch_no_raw_stroke_width" 6
expect_code_count "seeded violation corpus" "catch_no_raw_asset_path" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_no_nested_rounded_rectangles" \
  1
expect_code_count \
  "seeded violation corpus" \
  "catch_icon_button_requires_tooltip" \
  1
expect_code_count "seeded violation corpus" "catch_no_allow_debt" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_use_named_catch_field_constructor" \
  1
expect_code_count "seeded violation corpus" "catch_no_raw_network_image" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_no_presentation_platform_import" \
  1
expect_code_count "seeded violation corpus" "catch_no_tokens_prop_drilling" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_no_presentation_repository_reach" \
  1
expect_code_count "seeded violation corpus" "catch_no_legacy_spacing_token" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_no_low_level_typography_role" \
  1
expect_code_count \
  "seeded violation corpus" \
  "catch_screen_gutter_uses_semantic_insets" \
  1
expect_code_count "seeded violation corpus" "catch_text_requires_style" 1
expect_code_count "seeded violation corpus" "catch_shell_owns_tab_scaffold" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_field_requires_section_context" \
  2
expect_code_count \
  "seeded violation corpus" \
  "catch_field_geometry_is_section_owned" \
  2
expect_code_count \
  "seeded violation corpus" \
  "catch_field_divider_is_section_owned" \
  2
expect_code_count \
  "seeded violation corpus" \
  "catch_async_requires_state_surface" \
  1
expect_code_count \
  "seeded violation corpus" \
  "catch_async_requires_retry" \
  1
expect_code_count \
  "seeded violation corpus" \
  "catch_error_state_requires_action" \
  3
expect_code_count "seeded violation corpus" "catch_no_raw_error_surface" 1
expect_code_count \
  "seeded violation corpus" \
  "catch_no_shell_local_measurement" \
  1

probe_path="$probe_root/packages/catch_events/lib/parts/drawing_migration_lint_probe.dart"
stage_probe "drawing steer rejects SDK constructors and inherited drawing" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart' as fw;
typedef SurfaceAlias = fw.ColoredBox;
class FeatureShell extends fw.ColoredBox {
  const FeatureShell():super(color: fw.Colors.transparent);
}
fw.Widget drawingProbe() => SurfaceAlias(
  color: fw.Colors.transparent, child: const fw.Opacity(opacity: 1),
);
DART
expect_probe exact catch_no_raw_surface_shell 3

stage_probe "drawing strategy bases belong in the library" <<'DART'
import 'package:material_ui/material_ui.dart' as fw;
abstract class FeaturePainter extends fw.CustomPainter {}
abstract class FeatureClipper extends fw.CustomClipper<fw.Path> {}
abstract class FeatureDecoration extends fw.Decoration {}
DART
expect_probe exact catch_no_raw_surface_shell 3

stage_probe "drawing steer permits arrangement, library primitives and unavailable families" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
Widget arrangementProbe(BuildContext context) => Column(children: [
  const CatchText('Library'),
  const Row(), const Stack(), const SizedBox.shrink(),
  const Padding(padding: CatchInsets.pageBody),
  const Icon(Icons.close),
  const Tooltip(message: 'Help', child: SizedBox.shrink()),
]);
DART
expect_probe exact catch_no_raw_surface_shell 0

for drawing_scope in \
  "packages/catch_events/lib/parts/drawing_boundary_probe.dart" \
  "lib/events/presentation/drawing_boundary_probe.dart"; do
  probe_path="$probe_root/$drawing_scope"
  stage_probe "drawing boundary delegates existing diagnostics $drawing_scope" <<'DART'
import 'package:material_ui/material_ui.dart';
typedef CardAlias = Card;
typedef ImageAlias = Image;
List<Widget> drawingBoundaryProbe(String url) => [
  const Card(child: SizedBox.shrink()),
  const CardAlias(child: SizedBox.shrink()),
  Image.network(url), ImageAlias.network(url),
];
DART
  expect_probe exact catch_no_raw_surface_shell 0
  expect_probe exact catch_no_raw_material_control 2
  expect_probe exact catch_no_raw_network_image 2
done

probe_path="$probe_root/packages/catch_pages/lib/parts/picker_lint_probe.dart"
stage_probe "Flutter's own pickers are refused" <<'DART'
import 'package:material_ui/material_ui.dart' as fw;
Future<void> pickerProbe(fw.BuildContext context, DateTime now) async {
  await fw.showDatePicker(context: context, firstDate: now, lastDate: now);
  await fw.showTimePicker(context: context, initialTime: fw.TimeOfDay.now());
}
DART
expect_probe exact catch_no_raw_material_control 2

probe_path="$probe_root/lib/hosts/presentation/error_recovery_lint_probe.dart"
stage_probe "canonical error recovery rejects empty actions" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/catch_ui.dart' as ui;
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:material_ui/material_ui.dart';

final missingRecovery = CatchErrorState(title: 'Error', message: 'Try again');
final emptyRecovery = CatchErrorState(title: 'Error', message: 'Try again', actions: const []);
final nullRecovery = CatchErrorState(title: 'Error', message: 'Try again', onRetry: null);
final explicitFullScreen = CatchErrorState(title: 'Error', message: 'Try again', mode: CatchErrorStateMode.fullScreen);
final inline = CatchErrorState(title: 'Error', message: 'Try again', mode: CatchErrorStateMode.inline);
final compact = CatchErrorState(title: 'Error', message: 'Try again', mode: ui.CatchErrorStateMode.compact);
final localizedInline = CatchLocalizedErrorState(Exception('Error'), mode: CatchErrorStateMode.inline);
final localizedCompact = CatchLocalizedErrorState(Exception('Error'), mode: ui.CatchErrorStateMode.compact);
void recover() {}
final retry = CatchErrorState(title: 'Error', message: 'Try again', onRetry: recover, retryLabel: 'Retry');
final exit = CatchErrorState(title: 'Error', message: 'Try again', actions: [CatchButton.text(label: 'Back', onPressed: recover)]);
DART
expect_probe exact catch_error_state_requires_action 4

probe_path="$probe_root/packages/catch_pages/lib/event/widgets/bottom_bar_lint_probe.dart"
stage_probe "a bottom bar that paints itself is not a dock" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class ProbeSignInCtaBar extends StatelessWidget {
  const ProbeSignInCtaBar({super.key});

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, child: CatchButton(label: 'Go', onPressed: () {}));
}

class ProbeBookingDock extends StatelessWidget {
  const ProbeBookingDock({super.key});

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: t.surface),
      child: CatchButton(label: 'Book', onPressed: () {}),
    );
  }
}

class ProbeRoute extends StatelessWidget {
  const ProbeRoute({super.key, required this.saving});

  final bool saving;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: const SizedBox.shrink(),
    bottomNavigationBar: saving
        ? const SafeArea(child: SizedBox.shrink())
        : CatchDock(primary: CatchDockAction(label: 'Save', onPressed: () {})),
  );
}

class ProbeRawRoute extends StatelessWidget {
  const ProbeRawRoute({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: const SizedBox.shrink(),
    bottomNavigationBar: ColoredBox(
      color: CatchTokens.of(context).surface,
      child: CatchButton(label: 'Save', onPressed: () {}),
    ),
  );
}
DART
expect_probe exact "catch_dock_owns_bottom_bar" 4

stage_probe "a dock in a bottom-bar slot is legal" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class ProbeSignInCtaBar extends StatelessWidget {
  const ProbeSignInCtaBar({super.key});

  @override
  Widget build(BuildContext context) =>
      CatchDock(primary: CatchDockAction(label: 'Go', onPressed: () {}));
}

class ProbeConsoleDock extends StatelessWidget {
  const ProbeConsoleDock({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchDock.custom(
      child: CatchButton(label: 'Reset', onPressed: () {}),
    );
  }
}

class ProbeRoute extends StatelessWidget {
  const ProbeRoute({super.key, required this.saving});

  final bool saving;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: const SafeArea(child: SizedBox.shrink()),
    bottomNavigationBar: saving ? null : const ProbeSignInCtaBar(),
  );
}
DART
expect_probe exact "catch_dock_owns_bottom_bar" 0

probe_path="$probe_root/lib/hosts/presentation/host_async_state_lint_probe.dart"
stage_probe "Host route-edge async-state violation" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final hostAsyncProvider = FutureProvider<int>((ref) async => 1);

class HostAsyncStateLintProbe extends ConsumerWidget {
  const HostAsyncStateLintProbe({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hostAsync = ref.watch(hostAsyncProvider);
    return Text(
      hostAsync.isLoading ? 'Loading' : 'Ready',
      style: CatchTextStyles.bodyM(context),
    );
  }
}
DART

expect_code_count \
  "Host route-edge async-state violation" \
  "catch_async_requires_state_surface" \
  1

probe_path="$probe_root/lib/events/presentation/consumer_async_state_lint_probe.dart"
stage_probe "Consumer route-edge async-state violation" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final eventAsyncProvider = FutureProvider<int>((ref) async => 1);

class ConsumerAsyncStateLintProbe extends ConsumerWidget {
  const ConsumerAsyncStateLintProbe({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventAsyncProvider);
    return Text(
      eventAsync.hasError ? 'Unavailable' : 'Ready',
      style: CatchTextStyles.bodyM(context),
    );
  }
}
DART

expect_code_count \
  "Consumer route-edge async-state violation" \
  "catch_async_requires_state_surface" \
  1

probe_path="$probe_root/lib/events/presentation/composed_async_state_lint_probe.dart"
stage_probe "composed CatchAsyncState clean case" <<'DART'
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final composedProvider = Provider<CatchAsyncState<int>>(
  (ref) => const CatchAsyncState.loading(),
);

class ComposedAsyncStateLintProbe extends ConsumerWidget {
  const ComposedAsyncStateLintProbe({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final composed = ref.watch(composedProvider);
    return CatchText(composed.hasError ? 'Unavailable' : 'Ready');
  }
}
DART

expect_probe clean

probe_path="$probe_root/lib/events/presentation/generated/prefixed_constructor_probe.dart"
stage_probe "prefixed constructor in authored generated-named directory" <<'DART'
import 'package:material_ui/material_ui.dart' as material;

class PrefixedConstructorProbe extends material.StatelessWidget {
  const PrefixedConstructorProbe({super.key});

  @override
  material.Widget build(material.BuildContext context) {
    return const material.Chip(
      label: material.Text('Raw prefixed control'),
    );
  }
}
DART

expect_code_count \
  "prefixed constructor in authored generated-named directory" \
  "catch_no_raw_material_control" \
  1

probe_path="$probe_root/lib/events/presentation/widgets/raw_menu_anchor_probe.dart"
stage_probe "raw menu anchor bypass" <<'DART'
import 'package:material_ui/material_ui.dart';

class RawMenuAnchorProbe extends StatelessWidget {
  const RawMenuAnchorProbe({super.key});

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: const [MenuItemButton(child: Text('Raw'))],
      builder: (_, controller, child) => TextButton(
        onPressed: controller.open,
        child: const Text('Open'),
      ),
    );
  }
}
DART

expect_code_count \
  "raw menu anchor bypass" \
  "catch_no_raw_button_control" \
  1

# The Event Detail page draws event photos as thumbnails, not the full-bleed
# backdrop. The rule covers the page's event_detail_ files.
probe_path="$probe_root/packages/catch_pages/lib/event/event_detail_photo_lint_probe.dart"
stage_probe "event detail backdrop image" <<'DART'
import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_events/parts/event_backdrop_image.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:flutter/widgets.dart';

Widget backdrop() =>
    EventBackdropImage(visual: eventActivityVisual(ActivityKind.running));
DART
expect_probe exact "catch_event_detail_prefers_photo_thumbnail" 1

probe_path="$probe_root/lib/events/presentation/widgets/event_detail_lint_probe.dart"

stage_probe "generated steering corpus" <"$generated_probe_path"
while IFS=$'\t' read -r code minimum; do
  expect_code_count "generated steering corpus" "$code" "$minimum"
done < <(
  node -e '
    const expectations = require(`./tool/design/generated/enforcement_expectations.json`);
    for (const [code, minimum] of Object.entries(expectations.generatedProbeMinimums)) {
      process.stdout.write(`${code}\t${minimum}\n`);
    }
  '
)

# A drawing exception is a reasoned ignore next to a live site; anything else
# is debt. Other UI rules take no ignore at all.
stage_probe "drawing exception with a reason" <<'DART'
import 'package:material_ui/material_ui.dart';

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
const probe = ColoredBox(color: Colors.transparent);
DART
expect_probe exact catch_no_raw_surface_shell 0
expect_probe exact catch_no_allow_debt 0

stage_probe "drawing exception without a reason" <<'DART'
import 'package:material_ui/material_ui.dart';

// ignore: catch_ui_lints/catch_no_raw_surface_shell
const probe = ColoredBox(color: Colors.transparent);
DART
expect_probe exact catch_no_raw_surface_shell 0
expect_probe exact catch_no_allow_debt 1

stage_probe "stale drawing exception" <<'DART'
// ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
const probe = 1;
DART
expect_probe exact catch_no_allow_debt 1

stage_probe "UI rules other than drawing take no ignore" <<'DART'
import 'package:material_ui/material_ui.dart';

// ignore: catch_ui_lints/catch_no_raw_color -- seeded reason
const probe = Color(0xFF123456);
DART
expect_code_count "UI rules other than drawing take no ignore" "catch_no_allow_debt" 1

stage_probe "transparent drawing still belongs to the library" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class CatchUiLintProbe extends StatelessWidget {
  const CatchUiLintProbe({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        ColoredBox(color: Colors.transparent, child: SizedBox.shrink()),
        ColoredBox(color: Color(0x00000000), child: SizedBox.shrink()),
        Padding(
          padding: CatchInsets.pageBody,
          child: SizedBox.shrink(),
        ),
      ],
    );
  }
}
DART

expect_probe exact catch_no_raw_surface_shell 2
expect_probe exact catch_no_raw_color 0

stage_probe "mutation pending per-mutation violation" <<'DART'
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EventDetailMutationProbeController {
  static final saveMutation = Mutation<void>();
  static final deleteMutation = Mutation<void>();
}

class CatchUiMutationProbe extends ConsumerWidget {
  const CatchUiMutationProbe({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saveMutation = ref.watch(
      EventDetailMutationProbeController.saveMutation,
    );
    final deleteMutationHandle =
        EventDetailMutationProbeController.deleteMutation;
    final deleteMutation = ref.watch(deleteMutationHandle);
    final saveFailed = saveMutation.hasError;
    return Text(deleteMutation.isPending || saveFailed ? 'Busy' : 'Ready');
  }
}
DART

expect_code_count \
  "mutation pending per-mutation violation" \
  "catch_mutation_pending_requires_error" \
  1

stage_probe "mutation pending per-mutation clean case" <<'DART'
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EventDetailMutationProbeController {
  static final saveMutation = Mutation<void>();
  static final deleteMutation = Mutation<void>();
}

class CatchUiMutationProbe extends ConsumerWidget {
  const CatchUiMutationProbe({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saveMutation = ref.watch(
      EventDetailMutationProbeController.saveMutation,
    );
    final deleteMutationHandle =
        EventDetailMutationProbeController.deleteMutation;
    final deleteMutation = ref.watch(deleteMutationHandle);
    if (saveMutation.hasError) {
      return const CatchText('Failed');
    }
    return Column(
      children: [
        CatchLocalizedErrorBanner.mutation(mutation: deleteMutation),
        CatchText(deleteMutation.isPending ? 'Deleting' : 'Ready'),
      ],
    );
  }
}
DART

expect_probe clean

probe_path="$probe_root/test/catch_ui_test_lint_probe_test.dart"
stage_probe "test reliability seeded violations" <<'DART'
import 'package:flutter_test/flutter_test.dart';

Future<void> main() async {
  testWidgets('seed test reliability diagnostics', (tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Save'), warnIfMissed: false);
    find.text('Save').first;
    await Future<void>.delayed(Duration.zero);
  });
}
DART

expect_code_count \
  "test reliability seeded violations" \
  "catch_no_brittle_pump_timing" \
  3
expect_code_count \
  "test reliability seeded violations" \
  "catch_no_positional_widget_finder" \
  1
expect_code_count \
  "test reliability seeded violations" \
  "catch_no_async_flush_hack" \
  1

# The analyzer hands a library's part files to the rules after its defining
# file, and each finding belongs to the file that holds it. The two files hold
# different counts, so a scan that reads only the defining file fails here.
probe_path="$probe_root/test/catch_ui_part_library_probe_test.dart"
stage_probe "a test library holding part files" <<'DART'
import 'package:flutter_test/flutter_test.dart';

part 'catch_ui_part_library_probe_cases.dart';

Future<void> main() async {
  testWidgets('seed one diagnostic of each kind', (tester) async {
    await tester.pumpAndSettle();
    find.text('Save').first;
    await Future<void>.delayed(Duration.zero);
  });
}
DART
expect_probe exact catch_no_brittle_pump_timing 1
expect_probe exact catch_no_positional_widget_finder 1
expect_probe exact catch_no_async_flush_hack 1
part_probe_file="$(dirname "$current_probe_file")/catch_ui_part_library_probe_cases.dart"
cat >"$part_probe_file" <<'DART'
part of 'catch_ui_part_library_probe_test.dart';

Future<void> seedCases(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pumpAndSettle();
  find.text('Save').last;
  find.text('Save').at(1);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}
DART
current_probe_file="$part_probe_file"
printf '%s\tcase\t%s\t0\n' "$current_probe_file" "a part file of a test library" >> "$probe_manifest"
expect_probe exact catch_no_brittle_pump_timing 2
expect_probe exact catch_no_positional_widget_finder 2
expect_probe exact catch_no_async_flush_hack 3

# The feedback rule blocks generic Flutter messenger access across app and
# package roots, including aliases, tear-offs, actions, and clearing APIs.
for feedback_scope in \
  "lib/hosts/presentation/feedback_probe.dart" \
  "apps/consumer/lib/feedback_probe.dart" \
  "apps/host/lib/feedback_probe.dart" \
  "packages/catch_events/lib/parts/feedback_probe.dart" \
  "packages/catch_ui/lib/src/components/feedback_probe.dart"; do
  probe_path="$probe_root/$feedback_scope"
  stage_probe "resolved feedback $feedback_scope" <<'DART'
import 'package:material_ui/material_ui.dart' as material;

typedef SnackAlias = material.SnackBar;

  List<Object?> rawFeedback(material.BuildContext context) {
  final snack = material.SnackBar(content: const material.SizedBox.shrink());
  final alias = SnackAlias(content: const material.SizedBox.shrink());
  final banner = material.MaterialBanner(
    content: const material.SizedBox.shrink(),
    actions: const [material.SizedBox.shrink()],
  );
  final makeSnack = material.SnackBar.new;
  final makeBanner = material.MaterialBanner.new;
  final action = material.SnackBarAction(label: 'Open', onPressed: () {});
  final makeAction = material.SnackBarAction.new;
  final themeData = material.SnackBarThemeData();
  final theme = material.SnackBarTheme(data: themeData, child: const material.SizedBox());
  final makeTheme = material.SnackBarTheme.new;
  final messenger = material.ScaffoldMessenger.of(context);
  final maybeMessenger = material.ScaffoldMessenger.maybeOf(context);
  final messengerWidget = material.ScaffoldMessenger(
    child: const material.SizedBox.shrink(),
  );
  messenger.showSnackBar(snack);
  messenger.showMaterialBanner(banner);
  messenger.clearSnackBars();
  messenger.hideCurrentSnackBar();
  messenger.removeCurrentSnackBar();
  messenger.clearMaterialBanners();
  messenger.hideCurrentMaterialBanner();
  messenger.removeCurrentMaterialBanner();
  final publishSnack = messenger.showSnackBar;
  final publishBanner = material.ScaffoldMessenger.of(context).showMaterialBanner;
  final material.ScaffoldMessengerState? typedMessenger = maybeMessenger;
  final app = material.MaterialApp(
    scaffoldMessengerKey: material.GlobalKey<material.ScaffoldMessengerState>(),
    home: const material.SizedBox(),
  );
  return [alias, makeSnack, makeBanner, action, makeAction, themeData, theme, makeTheme, publishSnack,
    publishBanner, typedMessenger, messengerWidget, app];
}
DART
  expect_code_count "resolved feedback $feedback_scope" "catch_use_canonical_feedback" 33
  expect_probe exact catch_use_canonical_feedback 33
  stage_probe "status placement $feedback_scope" <<'DART'
import 'package:catch_ui/catch_ui.dart' as ui;
typedef StripAlias = ui.CatchBanner;
List<Object> forbiddenPlacement() => [
  const ui.CatchBanner.statuses(statuses: []),
  const StripAlias.statuses(statuses: []),
  ui.CatchBanner.statuses,
];
DART
  expect_code_count "status placement $feedback_scope" "catch_status_strip_is_layout_owned" 3
  expect_probe exact catch_status_strip_is_layout_owned 3
  stage_probe "arrival placement $feedback_scope" <<'DART'
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart' as ui;
import 'package:firebase_messaging/firebase_messaging.dart' as fcm;
import 'package:flutter/widgets.dart';
typedef NoticeOverlayAlias = ui.CatchNoticeOverlay;
List<Object> forbiddenArrivals() => [
  const ui.CatchNoticeOverlay(child: SizedBox()),
  const NoticeOverlayAlias(child: SizedBox()),
  ui.CatchNoticeOverlay.new,
  fcm.FirebaseMessaging.onMessage,
];
DART
  expect_code_count "arrival placement $feedback_scope" "catch_notice_host_is_app_owned" 3
  expect_code_count "arrival delivery $feedback_scope" "catch_notification_delivery_is_service_owned" 1
done

probe_path="$probe_root/packages/catch_pages/lib/frame/app_router_root.dart"
stage_probe "global arrival host owner" <<'DART'
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:flutter/widgets.dart';
final host = CatchNoticeOverlay(child: const SizedBox());
DART
expect_probe exact catch_notice_host_is_app_owned 0

probe_path="$probe_root/packages/platform/lib/push/fcm_service.dart"
stage_probe "foreground transport owner" <<'DART'
import 'package:firebase_messaging/firebase_messaging.dart';
final foreground = FirebaseMessaging.onMessage;
DART
expect_probe exact catch_notification_delivery_is_service_owned 0

probe_path="$probe_root/packages/catch_ui/lib/src/patterns/catch_screen.dart"
stage_probe "status owner CatchScreen" <<'DART'
import 'package:catch_ui/catch_ui.dart';
final status = CatchBanner.statuses(statuses: const []);
DART
expect_probe exact catch_status_strip_is_layout_owned 0

for non_status_owner in \
  "packages/catch_events/lib/parts/catch_route_scaffold.dart" \
  "packages/catch_events/lib/parts/catch_scaffold.dart" \
  "packages/catch_ui/lib/src/patterns/catch_view_screen.dart"; do
  probe_path="$probe_root/$non_status_owner"
  stage_probe "retired or delegating status non-owner $non_status_owner" <<'DART'
import 'package:catch_ui/catch_ui.dart';
final status = CatchBanner.statuses(statuses: const []);
DART
  expect_probe exact catch_status_strip_is_layout_owned 1
done

probe_path="$probe_root/lib/consumer/presentation/feedback_api_probe.dart"
stage_probe "canonical feedback API" <<'DART'
import 'package:flutter/widgets.dart';
void showCatchNotice(BuildContext context, String message) {}
void owner(BuildContext context) => showCatchNotice(context, 'Saved');
DART
expect_probe exact catch_use_canonical_feedback 0

# No source path grants an exemption for raw framework feedback.
for feedback_scope in \
  "packages/catch_ui/lib/src/components/snack_bar_consumer.dart" \
  "packages/catch_events/lib/parts/catch_error_notice_consumer.dart"; do
  probe_path="$probe_root/$feedback_scope"
  stage_probe "feedback non-owner $feedback_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

void feedbackConsumer(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: SizedBox.shrink()),
  );
}
DART
  expect_probe exact catch_use_canonical_feedback 3
done

probe_path="$probe_root/lib/consumer/presentation/feedback_probe.dart"
stage_probe "canonical API and same-name non-framework symbols" <<'DART'
import 'package:material_ui/material_ui.dart' as material;
import 'package:catch_ui/catch_ui.dart' as ui;
void showCatchNotice(material.BuildContext context, String message) {}
void showCatchNoticeError(material.BuildContext context, Object error) {}

class SnackBar {}
class MaterialBanner {}
class CatchBanner { CatchBanner.statuses(); }
class ScaffoldMessengerState {
  void showSnackBar(Object notice) {}
  void showMaterialBanner(Object notice) {}
}

List<Object> allowedFeedback(material.BuildContext context) {
  showCatchNotice(context, 'Saved');
  showCatchNoticeError(context, StateError('example'));
  final messenger = ScaffoldMessengerState();
  messenger.showSnackBar(SnackBar());
  messenger.showMaterialBanner(MaterialBanner());
  return [
    SnackBar.new, MaterialBanner.new, messenger.showSnackBar,
    CatchBanner.statuses(), CatchBanner.statuses,
    ui.CatchNotice.inline(body: 'Inline'), ui.CatchNotice.inline,
    const ui.CatchBannerStatusScope(statuses: [], child: material.SizedBox()),
  ];
}
DART
expect_probe exact catch_use_canonical_feedback 0
expect_probe exact catch_status_strip_is_layout_owned 0

# Views switch through CatchViewScreen only: a tab bar over a View or Tab
# enum in app code is a hand-built switch, in any of its shapes. A filter enum
# narrows a list in the body and stays legal.
probe_path="$probe_root/apps/host/lib/events/view_switch_probe_body.dart"
stage_probe "hand-built view switch" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum ProbeView { first, second }

enum ProbeTab { first, second }

enum ProbeFilter { all, open }

Widget segmentedView() => CatchPageTabBar<ProbeView>.segmented(
  selected: ProbeView.first,
  label: 'Views',
  onChanged: (_) {},
  options: const [
    CatchOption(value: ProbeView.first, label: 'First'),
    CatchOption(value: ProbeView.second, label: 'Second'),
  ],
);

Widget segmentedTab() => CatchPageTabBar<ProbeTab>.segmented(
  selected: ProbeTab.first,
  onChanged: (_) {},
  options: const [
    CatchOption(value: ProbeTab.first, label: 'First'),
    CatchOption(value: ProbeTab.second, label: 'Second'),
  ],
);

Widget filter() => CatchPageTabBar<ProbeFilter>.segmented(
  selected: ProbeFilter.all,
  label: 'Filter',
  onChanged: (_) {},
  options: const [
    CatchOption(value: ProbeFilter.all, label: 'All'),
    CatchOption(value: ProbeFilter.open, label: 'Open'),
  ],
);
DART
expect_probe exact "catch_view_switch_requires_view_screen" 2

# The screen frame is the one owner of a page scroll: CatchScreen and
# CatchScreenView scroll their body, so a body that scrolls itself goes in
# their fixed forms. A horizontal list, a fixed screen's pane and a page body
# under the scrolling frame stay legal.
probe_path="$probe_root/apps/host/lib/events/scroll_owner_probe_screen.dart"
stage_probe "second page scroll" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum ProbeScrollView { first, second }

Widget paneUnderScrollingFrame() =>
    CatchScreen(body: CatchPane(child: const SizedBox()));

Widget listUnderScrollingFrame(bool wide) => CatchScreen(
  body: wide ? ListView(children: const []) : const SizedBox(),
);

Widget scrollViewUnderScrollingView() => CatchViewScreen<ProbeScrollView>(
  topBar: CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Views'),
  label: 'Views',
  selected: ProbeScrollView.first,
  onSelected: (_) {},
  views: [
    CatchScreenView(
      value: ProbeScrollView.first,
      label: 'First',
      body: SingleChildScrollView(child: const SizedBox()),
    ),
    CatchScreenView.fixed(
      value: ProbeScrollView.second,
      label: 'Second',
      body: CatchPane(child: const SizedBox()),
    ),
  ],
);

Widget horizontalStrip() => CatchScreen(
  body: ListView(scrollDirection: Axis.horizontal, children: const []),
);

Widget paneOnFixedFrame() =>
    CatchScreen.fixed(body: CatchPane(child: const SizedBox()));

Widget pageBodyOnScrollingFrame() =>
    CatchScreen(body: CatchPageBody.screen(child: const SizedBox()));
DART
expect_probe exact "catch_one_page_scroll_owner" 3

# A top bar's labelled button goes in its button slot, which sizes it for the
# window and holds one; a quiet text button is its action. A CatchButton built
# anywhere in actions, in any branch or constructor, is a second, hand-sized
# button. Icon actions and menus beside the slot stay legal.
probe_path="$probe_root/apps/host/lib/events/top_bar_button_probe.dart"
stage_probe "button in top-bar actions" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

Widget bar(bool wide) => CatchTopBar(
  variant: CatchTopBarVariant.tool,
  title: 'Events',
  actions: [
    CatchButton(label: 'New event', onPressed: () {}),
    if (wide)
      CatchButton.text(label: 'Done', onPressed: () {})
    else
      CatchIconAction.toolbar(
        icon: CatchIcons.add,
        tooltip: 'New event',
        onPressed: () {},
      ),
  ],
);

Widget slot() => CatchTopBar(
  variant: CatchTopBarVariant.tool,
  title: 'Events',
  action: CatchTopBarAction(label: 'Done', onPressed: () {}),
  button: CatchTopBarAction(label: 'New event', onPressed: () {}),
  actions: [
    CatchIconAction.toolbar(
      icon: CatchIcons.filters,
      tooltip: 'Filters',
      onPressed: () {},
    ),
    CatchActionMenu<String>(
      tooltip: 'More',
      onSelected: (_) {},
      items: const [CatchActionMenuItem(value: 'share', label: 'Share')],
    ),
  ],
);

Widget view() => CatchViewScreen<String>(
  topBar: const CatchTopBar(variant: CatchTopBarVariant.tabHome, title: 'People'),
  label: 'People views',
  selected: 'people',
  onSelected: (_) {},
  views: [
    CatchScreenView(
      value: 'people',
      label: 'People',
      actions: [CatchButton(label: 'Add', onPressed: () {})],
      body: const SizedBox(),
    ),
    CatchScreenView(
      value: 'forms',
      label: 'Forms',
      button: CatchTopBarAction(label: 'New form', onPressed: () {}),
      body: const SizedBox(),
    ),
  ],
);

Widget pane() => CatchPaneHeader(
  title: 'Guests',
  button: CatchTopBarAction(label: 'Add guest', onPressed: () {}),
  actions: [CatchButton(label: 'Add guest', onPressed: () {})],
);
DART
expect_probe exact "catch_top_bar_button_uses_slot" 4

# Buttons side by side are children of a CatchStack row, which measures their
# labels. One stretched by hand, or wrapped inside an equal row, is reported in
# any branch; a direct child, a rail and other stretched widgets stay legal.
probe_path="$probe_root/apps/host/lib/events/button_row_probe.dart"
stage_probe "buttons in a row" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

final _anchor = GlobalKey();

Widget stretched(bool on) => Row(
  children: [
    Expanded(child: CatchButton(label: 'Reject', onPressed: () {})),
    Flexible(
      child: on
          ? CatchButton(label: 'Pause', onPressed: () {})
          : const CatchText('Paused'),
    ),
    const Expanded(child: CatchText('Two seats left')),
  ],
);

Widget wrapped(bool on) => CatchStack(
  direction: CatchStackDirection.row,
  equal: true,
  children: [
    if (on)
      Builder(
        builder: (context) => CatchButton(label: 'Invite', onPressed: () {}),
      ),
    CatchButton(key: _anchor, label: 'Share', onPressed: () {}),
  ],
);

Widget rail() => CatchStack(
  direction: CatchStackDirection.row,
  railWidth: CatchStackSize.fit,
  children: [
    CatchButton(label: 'Next guest', onPressed: () {}),
    CatchButton(label: 'Undo', onPressed: () {}),
  ],
);
DART
expect_probe exact "catch_button_row_measures_labels" 3

# "…" is CatchActionMenu, which draws it. The icon on a button that anchors a
# menu by hand, or on any other control, is reported; the menu itself and a
# same-named icon of the caller's own stay legal, and so does the kit's file.
for more_scope in \
  "packages/catch_ui/lib/src/components/catch_action_menu.dart" \
  "packages/catch_events/lib/parts/more_menu_probe.dart" \
  "apps/host/lib/events/more_menu_probe.dart"; do
  probe_path="$probe_root/$more_scope"
  stage_probe "more icon ownership $more_scope" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

abstract final class OwnIcons {
  static const more = IconData(1);
}

Widget anchored() => CatchMenu<String>.anchored(
  items: const [CatchMenuItem(value: 'share', label: 'Share')],
  builder: (context, controller, _) => CatchIconAction.toolbar(
    icon: CatchIcons.more,
    tooltip: 'More',
    onPressed: controller.open,
  ),
);

Widget glyph() => CatchIcon(CatchIcons.more);

Widget own() => const CatchIcon(OwnIcons.more);

Widget menu() => CatchActionMenu<String>(
  tooltip: 'More',
  items: const [CatchActionMenuItem(value: 'share', label: 'Share')],
);
DART
  if [[ "$more_scope" == packages/catch_ui/* ]]; then
    expect_probe exact "catch_more_icon_uses_action_menu" 0
  else
    expect_probe exact "catch_more_icon_uses_action_menu" 2
  fi
done

# Ways every page has left: a field as a row, a date in its own order, and a
# capture that draws a copy of its page.
for left_scope in \
  "packages/catch_ui/lib/src/patterns/left_behind_probe.dart" \
  "apps/host/lib/events/left_behind_probe.dart" \
  "apps/host/test/ui_captures/left_behind_probe.dart"; do
  probe_path="$probe_root/$left_scope"
  stage_probe "ways every page has left $left_scope" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

Widget row() => const CatchField.read(title: 'Someone');
Widget entry(TextEditingController name) => CatchField.input(title: 'Name', controller: name);
String monthFirst(DateTime at) => DateFormat.MMMEd().format(at);
String ownOrder(DateTime at) => DateFormat('d/M').format(at);
String monthAlone(DateTime at) => DateFormat.MMMM().format(at);
Widget bar() => const CatchTopBar(title: 'A page');
DART
  case "$left_scope" in
    packages/catch_ui/*) expect_probe exact "catch_field_draws_no_page_row" 0; expect_probe exact "catch_capture_opens_the_page" 0 ;;
    */test/*) expect_probe exact "catch_field_draws_no_page_row" 0; expect_probe exact "catch_capture_opens_the_page" 1 ;;
    *) expect_probe exact "catch_field_draws_no_page_row" 1; expect_probe exact "catch_dates_are_day_first" 2; expect_probe exact "catch_capture_opens_the_page" 0 ;;
  esac
done

# An event's time is read on its own clock: in a formatter, a part of the date,
# and through a variable. Comparing instants is right.
probe_path="$probe_root/apps/host/lib/events/event_clock_probe.dart"
stage_probe "an event's own clock" <<'DART'
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_platform/time/time_formatters.dart';

String shown(Event event) => AppTimeFormatters.time(event.startTime);
int hour(Event event) => event.endTime.hour;
String kept(Event event) {
  final start = event.startTime;
  return EventFormatters.shortDate(start);
}

String right(Event event) => AppTimeFormatters.time(event.localStartTime);
bool over(Event event, DateTime now) => event.endTime.isBefore(now);
String ago(Event event, DateTime now) =>
    AppTimeFormatters.compactRelativeTime(event.startTime, now: now);
DART
expect_probe exact "catch_event_time_on_its_own_clock" 3

# Only the exact shared text-entry primitive owns the raw TextField. Its
# package neighbor and a same-named app file remain ordinary consumers.
for input_scope in \
  "packages/catch_ui/lib/src/primitives/catch_text_input.dart" \
  "packages/catch_ui/lib/src/primitives/text_input_consumer.dart" \
  "packages/catch_events/lib/parts/catch_text_input.dart"; do
  probe_path="$probe_root/$input_scope"
  stage_probe "text input ownership $input_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget inputProbe() => const TextField();
DART
  if [[ "$input_scope" == "packages/catch_ui/lib/src/primitives/catch_text_input.dart" ]]; then
    expect_probe exact catch_no_raw_button_control 0
    expect_probe clean
  else
    expect_probe exact catch_no_raw_button_control 1
  fi
done

# Menu overlays are owned by the exact package anchor, not neighboring files.
for menu_scope in \
  "packages/catch_ui/lib/src/components/catch_menu.dart" \
  "packages/catch_ui/lib/src/components/menu_anchor_consumer.dart" \
  "packages/catch_events/lib/parts/catch_menu.dart"; do
  probe_path="$probe_root/$menu_scope"
  stage_probe "menu anchor ownership $menu_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget menuProbe() => MenuAnchor(menuChildren: const []);
DART
  if [[ "$menu_scope" == "packages/catch_ui/lib/src/components/catch_menu.dart" ]]; then
    expect_probe exact catch_no_raw_button_control 0
    expect_probe clean
  else
    expect_probe exact catch_no_raw_button_control 1
  fi
done

# Extracted L1 definitions retain their exact ownership; a new neighbor does not.
for foundation_scope in \
  "packages/catch_ui/lib/src/foundations/catch_text_styles.dart" \
  "packages/catch_ui/lib/src/foundations/typography_consumer.dart"; do
  probe_path="$probe_root/$foundation_scope"
  stage_probe "foundation definition ownership $foundation_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

const probeStyle = TextStyle();
DART
  if [[ "$foundation_scope" == "packages/catch_ui/lib/src/foundations/catch_text_styles.dart" ]]; then
    expect_probe clean
  else
    expect_probe exact catch_no_raw_text_style 1
  fi
done

for image_scope in \
  "packages/catch_ui/lib/src/primitives/catch_network_image.dart" \
  "packages/catch_ui/lib/src/primitives/network_image_consumer.dart"; do
  probe_path="$probe_root/$image_scope"
  stage_probe "network image ownership $image_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget imageProbe(String url) => Image.network(url);
DART
  if [[ "$image_scope" == "packages/catch_ui/lib/src/primitives/catch_network_image.dart" ]]; then
    expect_probe clean
  else
    expect_probe exact catch_no_raw_network_image 1
  fi
done

# L0 definitions own literal values; only the token package receives this
# exemption. The identical app-local definition must still be diagnosed.
for token_scope in \
  "packages/catch_tokens/lib/src/primitives/token_probe.dart" \
  "lib/events/presentation/widgets/token_probe.dart"; do
  probe_path="$probe_root/$token_scope"
  stage_probe "token definition ownership $token_scope" <<'DART'
import 'package:material_ui/material_ui.dart';

const Color tokenProbeColor = Color(0xFF123456);
DART
  if [[ "$token_scope" == packages/catch_tokens/* ]]; then
    expect_probe clean
  else
    expect_code_count "app-local token definition" "catch_no_raw_color" 1
  fi
done

probe_path="$probe_root/lib/events/presentation/widgets/token_consumer_probe.dart"
stage_probe "extracted component geometry token consumers" <<'DART'
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

class TokenConsumerProbe extends StatelessWidget {
  const TokenConsumerProbe({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: CatchFieldTokens.leadingIconExtent,
    height: CatchFieldTokens.boxMinHeight,
  );
}
DART
expect_probe clean


probe_path="$probe_root/lib/events/presentation/widgets/row_boundary_probe.dart"
stage_probe "resolved row geometry boundaries" <<'DART'
import 'package:catch_ui/catch_ui.dart' as ui;
import 'package:catch_ui/src/patterns/catch_row_viewport.dart' as viewport;
import 'package:flutter/widgets.dart';

typedef SectionAlias = ui.CatchSection;
const side = EdgeInsets.symmetric(horizontal: 20);
Widget fabricatedWidth() => viewport.CatchRowViewportScope(width: 20, child: const SizedBox());
Widget inset() => Padding(padding: const EdgeInsets.symmetric(horizontal: 20),
  child: ui.CatchSection(children: const []));
Widget named() => Padding(padding: side, child: SectionAlias(children: const []));
Widget sliver() => SliverPadding(padding: const EdgeInsets.all(16),
  sliver: SliverToBoxAdapter(child: ui.CatchSection(children: const [])));
Widget boxed() => Container(padding: const EdgeInsets.only(left: 12),
  child: ui.CatchSection(children: const []));
Widget recognizer() => GestureDetector(onTap: () {}, child: const ui.CatchField.read(title: 'Someone'));
Widget paint() => ColoredBox(color: const Color(0xff222222), child: const ui.CatchField.read(title: 'Someone'));
Widget undated(int? day) => ui.CatchIndexRow(title: 'Untitled event', onTap: null, end: const ui.CatchRowEnd.none(),
  date: day == null ? null : ui.CatchIndexRowDate(day: 'Wed', date: '$day'));
DART
expect_code_count "resolved row geometry boundaries" "catch_index_row_keeps_its_date_tile" 1
expect_code_count "resolved row geometry boundaries" "catch_row_geometry_is_internal" 1
expect_code_count "resolved row geometry boundaries" "catch_section_adds_no_side_margin" 4
expect_code_count "resolved row geometry boundaries" "catch_field_owns_row_interaction" 2

probe_path="$probe_root/lib/events/presentation/widgets/row_valid_probe.dart"
stage_probe "valid section placement" <<'DART'
import 'package:catch_ui/catch_ui.dart' as ui;
import 'package:flutter/widgets.dart';
const top = EdgeInsets.only(top: 8);
Widget rows() => ui.CatchSection(children: const [ui.CatchField.read(title: 'Someone')]);
Widget vertical() => Padding(padding: const EdgeInsets.only(top: 20),
  child: ui.CatchSection(children: const []));
Widget named() => Padding(padding: top, child: ui.CatchSection(children: const []));
Widget undated(int? day) => ui.CatchIndexRow(title: 'Untitled event', onTap: null, end: const ui.CatchRowEnd.none(),
  date: day == null ? ui.CatchIndexRowDate.none(ui.CatchIcons.edit) : ui.CatchIndexRowDate(day: 'Wed', date: '$day'));
Widget inside() => ui.CatchSection(children: const [
  Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('A chip'))]);
typedef FieldAlias = ui.CatchField;
FieldAlias fieldFactory() => const ui.CatchField.read(title: 'Someone');
DART
expect_probe exact catch_row_geometry_is_internal 0
expect_probe exact catch_section_adds_no_side_margin 0
expect_probe exact catch_index_row_keeps_its_date_tile 0
expect_probe exact catch_field_owns_row_interaction 0

# Dependency direction and bounded-context rules. The arch/ folder is the only
# fixture path these rules place, so the UI fixtures above stay out of them.
# Each entry: repository path, expected code, source on one line (\n expands).
while IFS='|' read -r arch_path arch_code arch_source; do
  [[ -z "$arch_path" ]] && continue
  probe_path="$probe_root/arch/$arch_path"
  stage_probe "architecture $arch_code" <<< "$(printf '%b' "$arch_source")"
  expect_probe exact "$arch_code" 1
done <<'ARCH'
lib/events/domain/event.dart|catch_arch_domain_framework_import|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_events/lib/domain/event.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/kernel/lib/clock.dart|catch_arch_domain_clock_access|bool past(DateTime at) => at.isBefore(DateTime.now());
packages/catch_events/lib/domain/event_time.dart|catch_arch_domain_clock_access|bool past(DateTime at) => at.isBefore(DateTime.now());
lib/events/data/event_repository.dart|catch_arch_data_domain_presentation_import|import 'package:catch_dating_app/events/presentation/event_detail_screen.dart';
packages/catch_events/lib/data/event_repository.dart|catch_arch_data_stream_timeout|Stream<int> watch(Stream<int> s) => s.timeout(const Duration(seconds: 5));
lib/dashboard/presentation/widgets/dashboard_full.dart|catch_arch_cross_feature_presentation_import|import 'package:catch_dating_app/events/presentation/widgets/event_tiles/event_tiles.dart';
lib/events/presentation/widgets/event_pins_map.dart|catch_arch_presentation_plugin_import|import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
apps/consumer/lib/explore/widgets/map_button.dart|catch_arch_presentation_plugin_import|import 'package:url_launcher/url_launcher.dart';
lib/events/events.dart|catch_arch_barrel_presentation_export|export 'presentation/event_detail_screen.dart';
lib/explore/presentation/widgets/explore_body.dart|catch_arch_widget_ref_parameter|import 'package:flutter_riverpod/flutter_riverpod.dart';\nint rows(WidgetRef ref) => 1;
lib/explore/presentation/widgets/explore_city_picker.dart|catch_arch_widget_repository_provider_read|int read(dynamic ref) => ref\n    .watch(cityRepositoryProvider);
lib/chats/presentation/chat_route_state.dart|catch_arch_state_file_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
apps/host/lib/today/today_state.dart|catch_arch_state_file_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_events/lib/parts/event_row.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
lib/hosts/presentation/host_operations_screen.dart|catch_arch_misplaced_state_class|class HostScreenState {\n  const HostScreenState();\n  factory HostScreenState.from(Object source) => const HostScreenState();\n}
lib/hosts/presentation/host_operations_screen.dart|catch_arch_multi_route_screen_file|import 'package:flutter/widgets.dart';\nabstract class HomeScreen extends StatelessWidget {}\nabstract class OtherScreen extends StatelessWidget {}
lib/chats/presentation/inbox/chats_list_view_model.dart|catch_arch_undocumented_keep_alive|const value = {'keepAlive': true};\nconst other = Object();\nvoid set({bool keepAlive = false}) {}\nvoid call() => set(keepAlive: true);
lib/chats/presentation/chat_route_view_model.dart|catch_arch_manual_provider_declaration|import 'package:flutter_riverpod/flutter_riverpod.dart';\nfinal stateProvider = Provider<int>((ref) => 1);
apps/consumer/lib/some_entrypoint.dart|catch_arch_manual_provider_declaration|import 'package:flutter_riverpod/flutter_riverpod.dart';\nfinal stateProvider = Provider<int>((ref) => 1);
packages/platform/lib/device/clipboard.dart|catch_arch_manual_provider_declaration|import 'package:flutter_riverpod/flutter_riverpod.dart';\nObject providers() => [Provider<int>((ref) => 1)];
lib/explore/presentation/explore_discovery_window_controller.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/platform/lib/push/fcm_service.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
lib/hosts/events/presentation/host_events_cursor.dart|catch_arch_firestore_outside_data|import 'package:catch_platform/firebase/firebase_providers.dart';\nimport 'package:flutter_riverpod/flutter_riverpod.dart';\nObject read(ProviderContainer c) => c.read(firebaseFirestoreProvider).app;
lib/force_update/presentation/force_update_diagnostics.dart|catch_arch_firestore_outside_data|import 'package:firebase_core/firebase_core.dart';\nbool failed(Object error) => error is FirebaseException;
packages/catch_events/lib/parts/route_boundary.dart|catch_arch_provider_free_boundary|import 'package:catch_platform/routing/route_contract.dart';
packages/catch_events/lib/data/event_store.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_account/lib/data/session.dart|catch_arch_context_order_import|import 'package:catch_events/events.dart';
packages/catch_bookings/lib/domain/booking.dart|catch_arch_context_barrel_bypass|import 'package:catch_events/domain/event.dart';
lib/weddings/domain/wedding.dart|catch_arch_unmapped_file|class Wedding {}
lib/contexts/weddings/domain/wedding.dart|catch_arch_unmapped_file|class Wedding {}
lib/events/domain/event_model.dart|catch_arch_unmapped_file|class EventModel {}
lib/events/presentation/event_list_state.dart|catch_arch_provider_free_boundary|import 'package:go_router/go_router.dart';
packages/catch_events/lib/parts/row_boundary.dart|catch_arch_provider_free_boundary|import 'package:catch_events/data/event_repository.dart';
lib/explore/presentation/widgets/marked_body.dart|catch_arch_provider_free_boundary|// architecture: provider-free\nimport 'package:flutter_riverpod/flutter_riverpod.dart';
apps/host/lib/today/today_body.dart|catch_arch_provider_free_boundary|import 'package:flutter_riverpod/flutter_riverpod.dart';
apps/host/lib/today/today_state.dart|catch_arch_provider_free_boundary|import 'package:go_router/go_router.dart';
apps/host/lib/today/no_shifts_empty_state.dart|catch_arch_provider_free_boundary|import 'package:go_router/go_router.dart';
apps/host/lib/today/widgets/today_row.dart|catch_arch_provider_free_boundary|int read(dynamic ref) => ref\n    .watch(0);
apps/consumer/lib/explore/widgets/map_row.dart|catch_arch_provider_free_boundary|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_pages/lib/welcome/welcome_body.dart|catch_arch_provider_free_boundary|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_pages/lib/welcome/widgets/welcome_row.dart|catch_arch_provider_free_boundary|import 'package:flutter_riverpod/flutter_riverpod.dart';
lib/chats/presentation/chat_route_widget.dart|catch_arch_invalid_ignore|// ignore: catch_ui_lints/catch_arch_cross_feature_presentation_import -- stale exception\nclass ChatRouteWidget {}
packages/catch_formats/lib/domain/format_plan.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_formats/lib/domain/format_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_formats/lib/domain/format_time.dart|catch_arch_domain_clock_access|bool past(DateTime at) => at.isBefore(DateTime.now());
packages/catch_formats/lib/domain/format_events.dart|catch_arch_context_order_import|import 'package:catch_events/events.dart';
packages/catch_formats/lib/domain/format_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_events/lib/domain/event_format.dart|catch_arch_context_barrel_bypass|import 'package:catch_formats/domain/event_success_models.dart';
packages/catch_account/lib/domain/account_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_account/lib/domain/account_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_account/lib/domain/account_time.dart|catch_arch_domain_clock_access|bool expired(DateTime at) => at.isBefore(DateTime.now());
packages/catch_account/lib/data/account_profiles.dart|catch_arch_context_order_import|import 'package:catch_profiles/profiles.dart';
packages/catch_account/lib/data/account_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_profiles/lib/domain/profile_account.dart|catch_arch_context_barrel_bypass|import 'package:catch_account/domain/version.dart';
packages/catch_reviews/lib/domain/review_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_reviews/lib/domain/review_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_reviews/lib/domain/review_time.dart|catch_arch_domain_clock_access|bool late(DateTime at) => at.isBefore(DateTime.now());
packages/catch_reviews/lib/data/review_audience.dart|catch_arch_context_order_import|import 'package:catch_audience/audience.dart';
packages/catch_reviews/lib/data/review_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_audience/lib/domain/audience_review.dart|catch_arch_context_barrel_bypass|import 'package:catch_reviews/domain/review.dart';
packages/catch_safety/lib/domain/safety_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_safety/lib/domain/safety_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_safety/lib/domain/safety_time.dart|catch_arch_domain_clock_access|bool lapsed(DateTime at) => at.isBefore(DateTime.now());
packages/catch_safety/lib/data/safety_events.dart|catch_arch_context_order_import|import 'package:catch_events/events.dart';
packages/catch_safety/lib/data/safety_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_safety/lib/parts/block_row.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_events/lib/domain/event_safety.dart|catch_arch_context_barrel_bypass|import 'package:catch_safety/domain/blocked_user.dart';
packages/catch_payments/lib/domain/payment_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_payments/lib/domain/payment_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_payments/lib/domain/payment_time.dart|catch_arch_domain_clock_access|bool overdue(DateTime at) => at.isBefore(DateTime.now());
packages/catch_payments/lib/data/payment_bookings.dart|catch_arch_context_order_import|import 'package:catch_bookings/bookings.dart';
packages/catch_payments/lib/data/payment_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_payments/lib/parts/bill_badge.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_bookings/lib/domain/booking_payment.dart|catch_arch_context_barrel_bypass|import 'package:catch_payments/domain/payment.dart';
packages/catch_profiles/lib/domain/profile_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_profiles/lib/domain/profile_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_profiles/lib/domain/profile_time.dart|catch_arch_domain_clock_access|bool stale(DateTime at) => at.isBefore(DateTime.now());
packages/catch_profiles/lib/data/profile_events.dart|catch_arch_context_order_import|import 'package:catch_events/events.dart';
packages/catch_profiles/lib/data/profile_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_events/lib/domain/event_profile.dart|catch_arch_context_barrel_bypass|import 'package:catch_profiles/domain/user_profile.dart';
packages/catch_events/lib/domain/event_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_events/lib/domain/event_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_events/lib/domain/event_clock.dart|catch_arch_domain_clock_access|bool begun(DateTime at) => at.isBefore(DateTime.now());
packages/catch_events/lib/data/event_organizers.dart|catch_arch_context_order_import|import 'package:catch_organizers/organizers.dart';
packages/catch_events/lib/data/event_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_events/lib/parts/event_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_organizers/lib/domain/organizer_event.dart|catch_arch_context_barrel_bypass|import 'package:catch_events/domain/event.dart';
packages/catch_organizers/lib/domain/organizer_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_organizers/lib/domain/organizer_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_organizers/lib/domain/organizer_clock.dart|catch_arch_domain_clock_access|bool lapsed(DateTime at) => at.isBefore(DateTime.now());
packages/catch_organizers/lib/data/organizer_bookings.dart|catch_arch_context_order_import|import 'package:catch_bookings/bookings.dart';
packages/catch_organizers/lib/data/organizer_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_organizers/lib/parts/organizer_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_bookings/lib/domain/booking_organizer.dart|catch_arch_context_barrel_bypass|import 'package:catch_organizers/domain/organizer.dart';
packages/catch_bookings/lib/domain/booking_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_bookings/lib/domain/booking_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_bookings/lib/domain/booking_clock.dart|catch_arch_domain_clock_access|bool started(DateTime at) => at.isBefore(DateTime.now());
packages/catch_bookings/lib/data/booking_reviews.dart|catch_arch_context_order_import|import 'package:catch_reviews/reviews.dart';
packages/catch_bookings/lib/data/booking_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_bookings/lib/parts/booking_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_audience/lib/domain/audience_attendee.dart|catch_arch_context_barrel_bypass|import 'package:catch_bookings/domain/event_attendee.dart';
packages/catch_audience/lib/domain/audience_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_audience/lib/domain/audience_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_audience/lib/domain/audience_clock.dart|catch_arch_domain_clock_access|bool stale(DateTime at) => at.isBefore(DateTime.now());
packages/catch_audience/lib/data/audience_forms.dart|catch_arch_context_order_import|import 'package:catch_forms/forms.dart';
packages/catch_audience/lib/data/audience_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_audience/lib/parts/audience_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_messaging/lib/domain/conversation_audience.dart|catch_arch_context_barrel_bypass|import 'package:catch_audience/domain/audience_tags.dart';
packages/catch_insights/lib/domain/insights_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_insights/lib/domain/insights_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_insights/lib/domain/insights_clock.dart|catch_arch_domain_clock_access|bool stale(DateTime at) => at.isBefore(DateTime.now());
packages/catch_insights/lib/data/insights_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_insights/lib/parts/insights_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_insights/lib/data/insights_bookings.dart|catch_arch_context_barrel_bypass|import 'package:catch_bookings/domain/event_attendee.dart';
packages/catch_live/lib/domain/live_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_live/lib/domain/live_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_live/lib/domain/live_clock.dart|catch_arch_domain_clock_access|bool stale(DateTime at) => at.isBefore(DateTime.now());
packages/catch_live/lib/data/live_programmes.dart|catch_arch_context_order_import|import 'package:catch_programmes/programmes.dart';
packages/catch_live/lib/data/live_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_live/lib/parts/live_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_live/lib/data/live_events.dart|catch_arch_context_barrel_bypass|import 'package:catch_events/domain/event_draft.dart';
packages/catch_programmes/lib/domain/program_live.dart|catch_arch_context_barrel_bypass|import 'package:catch_live/domain/event_success_layout.dart';
packages/catch_programmes/lib/domain/program_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_programmes/lib/domain/program_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_programmes/lib/domain/program_clock.dart|catch_arch_domain_clock_access|bool started(DateTime at) => at.isBefore(DateTime.now());
packages/catch_programmes/lib/data/program_insights.dart|catch_arch_context_order_import|import 'package:catch_insights/insights.dart';
packages/catch_programmes/lib/data/program_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_programmes/lib/parts/program_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_insights/lib/data/insights_programmes.dart|catch_arch_context_barrel_bypass|import 'package:catch_programmes/domain/program_models.dart';
packages/catch_messaging/lib/domain/message_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_messaging/lib/domain/message_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_messaging/lib/domain/message_clock.dart|catch_arch_domain_clock_access|bool sent(DateTime at) => at.isBefore(DateTime.now());
packages/catch_messaging/lib/data/message_live.dart|catch_arch_context_order_import|import 'package:catch_live/live.dart';
packages/catch_messaging/lib/data/message_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_messaging/lib/parts/message_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_live/lib/data/live_messaging.dart|catch_arch_context_barrel_bypass|import 'package:catch_messaging/domain/chat_message.dart';
packages/catch_forms/lib/domain/form_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_forms/lib/domain/form_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_forms/lib/domain/form_clock.dart|catch_arch_domain_clock_access|bool closed(DateTime at) => at.isBefore(DateTime.now());
packages/catch_forms/lib/data/form_discovery.dart|catch_arch_context_order_import|import 'package:catch_discovery/discovery.dart';
packages/catch_forms/lib/data/form_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_forms/lib/parts/form_chip.dart|catch_arch_parts_provider_coupling|import 'package:flutter_riverpod/flutter_riverpod.dart';
packages/catch_discovery/lib/domain/discovery_form.dart|catch_arch_context_barrel_bypass|import 'package:catch_forms/domain/forms/host_form_definition.dart';
packages/catch_discovery/lib/domain/discovery_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_discovery/lib/domain/discovery_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_discovery/lib/domain/discovery_clock.dart|catch_arch_domain_clock_access|bool upcoming(DateTime at) => at.isAfter(DateTime.now());
packages/catch_discovery/lib/data/discovery_connections.dart|catch_arch_context_order_import|import 'package:catch_connections/connections.dart';
packages/catch_discovery/lib/data/discovery_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_connections/lib/domain/connection_saved_event.dart|catch_arch_context_barrel_bypass|import 'package:catch_discovery/domain/saved_event.dart';
packages/catch_connections/lib/domain/match_view.dart|catch_arch_domain_framework_import|import 'package:flutter/widgets.dart';
packages/catch_connections/lib/domain/match_store.dart|catch_arch_firestore_outside_data|import 'package:cloud_firestore/cloud_firestore.dart';
packages/catch_connections/lib/domain/match_clock.dart|catch_arch_domain_clock_access|bool expired(DateTime at) => at.isBefore(DateTime.now());
packages/catch_connections/lib/data/match_messaging.dart|catch_arch_context_order_import|import 'package:catch_messaging/messaging.dart';
packages/catch_connections/lib/data/match_route.dart|catch_arch_upward_layer_import|import 'package:catch_pages/frame/routing/router_frame.dart';
packages/catch_messaging/lib/domain/conversation_match.dart|catch_arch_context_barrel_bypass|import 'package:catch_connections/domain/match.dart';
ARCH

# A context promoted to its own package is still a context: another context's
# domain imports it through its public API, packages/catch_formats/lib/formats.dart.
probe_path="$probe_root/arch/packages/catch_events/lib/domain/event_format_barrel.dart"
stage_probe "context package barrel import" <<'DART'
import 'package:catch_formats/formats.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_domain_framework_import 0

# The account package's data layer is where its Firestore access belongs, and a
# later context reads account through packages/catch_account/lib/account.dart.
probe_path="$probe_root/arch/packages/catch_account/lib/data/account_reader.dart"
stage_probe "context package data layer reads Firestore" <<'DART'
import 'package:cloud_firestore/cloud_firestore.dart';

bool isMissing(Object error) =>
    error is FirebaseException && error.code == 'not-found';
DART
expect_probe exact catch_arch_firestore_outside_data 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_profiles/lib/domain/profile_account_barrel.dart"
stage_probe "account package barrel import" <<'DART'
import 'package:catch_account/account.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Reviews sits after account in the map: its data layer reads account through
# packages/catch_account/lib/account.dart, and audience reads reviews through
# packages/catch_reviews/lib/reviews.dart.
probe_path="$probe_root/arch/packages/catch_reviews/lib/data/review_account.dart"
stage_probe "reviews package reads account through its barrel" <<'DART'
import 'package:catch_account/account.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_audience/lib/domain/audience_review_barrel.dart"
stage_probe "reviews package barrel import" <<'DART'
import 'package:catch_reviews/reviews.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Safety is the first context package with a parts/ layer: its widgets draw
# with Material there without a domain finding, and a later context reads
# safety through packages/catch_safety/lib/safety.dart.
probe_path="$probe_root/arch/packages/catch_safety/lib/parts/block_badge.dart"
stage_probe "context package parts draw with Material" <<'DART'
import 'package:material_ui/material_ui.dart';

class BlockBadge extends StatelessWidget {
  const BlockBadge({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_events/lib/domain/event_safety_barrel.dart"
stage_probe "safety package barrel import" <<'DART'
import 'package:catch_safety/safety.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Payments sits after account in the map: its data layer reads account through
# packages/catch_account/lib/account.dart, its parts/ rows draw with Flutter
# widgets, and bookings reads payments through packages/catch_payments/lib/payments.dart.
probe_path="$probe_root/arch/packages/catch_payments/lib/data/payment_account.dart"
stage_probe "payments package reads account through its barrel" <<'DART'
import 'package:catch_account/account.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_payments/lib/parts/bill_total.dart"
stage_probe "payments package parts draw with Flutter widgets" <<'DART'
import 'package:flutter/widgets.dart';

class BillTotal extends StatelessWidget {
  const BillTotal({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_bookings/lib/domain/booking_payment_barrel.dart"
stage_probe "payments package barrel import" <<'DART'
import 'package:catch_payments/payments.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Profiles sits right after account in the map: its data layer reads account
# through packages/catch_account/lib/account.dart, its generated callable
# request sits in data/generated, and events reads profiles through
# packages/catch_profiles/lib/profiles.dart.
probe_path="$probe_root/arch/packages/catch_profiles/lib/data/profile_account.dart"
stage_probe "profiles package reads account through its barrel" <<'DART'
import 'package:catch_account/account.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_profiles/lib/data/generated/profile_patch.g.dart"
stage_probe "profiles package generated request reads its domain" <<'DART'
import 'package:catch_profiles/domain/user_profile.dart';
DART
expect_probe exact catch_arch_upward_layer_import 0
expect_probe exact catch_arch_context_barrel_bypass 0

probe_path="$probe_root/arch/packages/catch_events/lib/domain/event_profile_barrel.dart"
stage_probe "profiles package barrel import" <<'DART'
import 'package:catch_profiles/profiles.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Events sits after account, formats and profiles in the map: its data layer
# reads profiles through packages/catch_profiles/lib/profiles.dart, its parts/
# draw with Material, and organizers reads events through
# packages/catch_events/lib/events.dart.
probe_path="$probe_root/arch/packages/catch_events/lib/data/event_profiles.dart"
stage_probe "events package reads profiles through its barrel" <<'DART'
import 'package:catch_profiles/profiles.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_events/lib/parts/event_pill.dart"
stage_probe "events package parts draw with Material" <<'DART'
import 'package:material_ui/material_ui.dart';

class EventPill extends StatelessWidget {
  const EventPill({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_organizers/lib/domain/organizer_event_barrel.dart"
stage_probe "events package barrel import" <<'DART'
import 'package:catch_events/events.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Organizers sits after account, formats and events in the map: its data
# layer reads events through packages/catch_events/lib/events.dart, its
# parts/ draw with widgets and catch_ui, and bookings reads organizers
# through packages/catch_organizers/lib/organizers.dart.
probe_path="$probe_root/arch/packages/catch_organizers/lib/data/organizer_events.dart"
stage_probe "organizers package reads events through its barrel" <<'DART'
import 'package:catch_events/events.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_organizers/lib/parts/organizer_badge.dart"
stage_probe "organizers package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class OrganizerBadge extends StatelessWidget {
  const OrganizerBadge({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_bookings/lib/domain/booking_organizer_barrel.dart"
stage_probe "organizers package barrel import" <<'DART'
import 'package:catch_organizers/organizers.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Bookings sits after account, profiles, events, organizers and payments in
# the map: its data layer reads payments through
# packages/catch_payments/lib/payments.dart, its parts/ draw with widgets and
# catch_ui, and audience reads bookings through
# packages/catch_bookings/lib/bookings.dart.
probe_path="$probe_root/arch/packages/catch_bookings/lib/data/booking_payments.dart"
stage_probe "bookings package reads payments and events through their barrels" <<'DART'
import 'package:catch_events/events.dart';
import 'package:catch_payments/payments.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_bookings/lib/parts/booking_badge.dart"
stage_probe "bookings package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class BookingBadge extends StatelessWidget {
  const BookingBadge({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_audience/lib/domain/audience_bookings_barrel.dart"
stage_probe "bookings package barrel import" <<'DART'
import 'package:catch_bookings/bookings.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Audience sits after account, events, payments, bookings and reviews in the
# map: its data layer reads bookings and events through their barrels, its
# parts/ draw with Material, and messaging reads audience through
# packages/catch_audience/lib/audience.dart.
probe_path="$probe_root/arch/packages/catch_audience/lib/data/audience_events.dart"
stage_probe "audience package reads bookings and events through their barrels" <<'DART'
import 'package:catch_bookings/bookings.dart';
import 'package:catch_events/events.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_audience/lib/parts/audience_pill.dart"
stage_probe "audience package parts draw with Material" <<'DART'
import 'package:material_ui/material_ui.dart';

class AudiencePill extends StatelessWidget {
  const AudiencePill({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_messaging/lib/domain/conversation_audience_barrel.dart"
stage_probe "audience package barrel import" <<'DART'
import 'package:catch_audience/audience.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Insights sits last in the map: its data layer reads every earlier context
# it needs through that context's barrel, and its parts/ draw with widgets
# and catch_ui. No context comes after it, so none may import it.
probe_path="$probe_root/arch/packages/catch_insights/lib/data/insights_earlier.dart"
stage_probe "insights package reads earlier contexts through their barrels" <<'DART'
import 'package:catch_account/account.dart';
import 'package:catch_bookings/bookings.dart';
import 'package:catch_events/events.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_insights/lib/parts/insights_tile.dart"
stage_probe "insights package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class InsightsTile extends StatelessWidget {
  const InsightsTile({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

# Live sits after messaging and before programmes and insights in the map:
# its data layer reads earlier contexts through their barrels, actions/
# drive Riverpod mutations, its parts/ draw with widgets and catch_ui, and
# programmes reads live through packages/catch_live/lib/live.dart.
probe_path="$probe_root/arch/packages/catch_live/lib/data/live_earlier.dart"
stage_probe "live package reads earlier contexts through their barrels" <<'DART'
import 'package:catch_bookings/bookings.dart';
import 'package:catch_events/events.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_organizers/organizers.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_live/lib/actions/live_mutation.dart"
stage_probe "live package actions drive Riverpod mutations" <<'DART'
import 'package:flutter_riverpod/experimental/mutation.dart';

final liveMutation = Mutation<void>();
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_live/lib/parts/live_tile.dart"
stage_probe "live package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class LiveTile extends StatelessWidget {
  const LiveTile({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_programmes/lib/domain/program_live_barrel.dart"
stage_probe "live package barrel import" <<'DART'
import 'package:catch_live/live.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Programmes sits after live and before insights in the map: it reads
# live through packages/catch_live/lib/live.dart (above), its parts/ draw
# with widgets and catch_ui, and insights reads programmes through
# packages/catch_programmes/lib/programmes.dart.
probe_path="$probe_root/arch/packages/catch_programmes/lib/parts/program_tile.dart"
stage_probe "programmes package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class ProgramTile extends StatelessWidget {
  const ProgramTile({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_insights/lib/data/insights_programmes_barrel.dart"
stage_probe "programmes package barrel import" <<'DART'
import 'package:catch_programmes/programmes.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Messaging sits after audience and connections and before live in the map:
# it reads audience and connections through their barrels (above), its
# parts/ draw with widgets and catch_ui, and live reads messaging through
# packages/catch_messaging/lib/messaging.dart.
probe_path="$probe_root/arch/packages/catch_messaging/lib/parts/message_tile.dart"
stage_probe "messaging package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class MessageTile extends StatelessWidget {
  const MessageTile({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_live/lib/data/live_messaging_barrel.dart"
stage_probe "messaging package barrel import" <<'DART'
import 'package:catch_messaging/messaging.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Forms sits after account and events in the map: its data layer reads
# events through packages/catch_events/lib/events.dart, its parts/ draw
# with widgets and catch_ui, and discovery reads forms through
# packages/catch_forms/lib/forms.dart.
probe_path="$probe_root/arch/packages/catch_forms/lib/data/form_events.dart"
stage_probe "forms package reads events through its barrel" <<'DART'
import 'package:catch_events/events.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_forms/lib/parts/form_badge.dart"
stage_probe "forms package parts draw with widgets and catch_ui" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class FormBadge extends StatelessWidget {
  const FormBadge({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
DART
expect_probe exact catch_arch_domain_framework_import 0
expect_probe exact catch_arch_parts_provider_coupling 0
expect_probe exact catch_arch_upward_layer_import 0

probe_path="$probe_root/arch/packages/catch_discovery/lib/domain/discovery_form_barrel.dart"
stage_probe "forms package barrel import" <<'DART'
import 'package:catch_forms/forms.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Discovery sits after events, profiles and forms in the map: its data layer
# reads events and profiles through their barrels, and connections reads
# discovery through packages/catch_discovery/lib/discovery.dart.
probe_path="$probe_root/arch/packages/catch_discovery/lib/data/discovery_events.dart"
stage_probe "discovery package reads events and profiles through their barrels" <<'DART'
import 'package:catch_events/events.dart';
import 'package:catch_profiles/profiles.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_connections/lib/domain/connection_discovery_barrel.dart"
stage_probe "discovery package barrel import" <<'DART'
import 'package:catch_discovery/discovery.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# Connections sits after events, profiles and discovery in the map: its data
# layer reads events and profiles through their barrels, and messaging reads
# connections through packages/catch_connections/lib/connections.dart.
probe_path="$probe_root/arch/packages/catch_connections/lib/data/match_profiles.dart"
stage_probe "connections package reads events and profiles through their barrels" <<'DART'
import 'package:catch_events/events.dart';
import 'package:catch_profiles/profiles.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

probe_path="$probe_root/arch/packages/catch_messaging/lib/domain/conversation_connections_barrel.dart"
stage_probe "connections package barrel import" <<'DART'
import 'package:catch_connections/connections.dart';
DART
expect_probe exact catch_arch_context_barrel_bypass 0
expect_probe exact catch_arch_context_order_import 0

# A reasoned ignore next to the code silences its finding and nothing else.
probe_path="$probe_root/arch/lib/dashboard/presentation/widgets/dashboard_full.dart"
stage_probe "architecture reasoned ignore" <<'DART'
// ignore: catch_ui_lints/catch_arch_cross_feature_presentation_import -- seeded reason
import 'package:catch_dating_app/events/presentation/widgets/event_tiles/event_tiles.dart';
DART
expect_probe exact catch_arch_cross_feature_presentation_import 0
expect_probe exact catch_arch_invalid_ignore 0
expect_probe exact catch_no_allow_debt 0

# The provider and Firestore rules hold everywhere: an ignore is itself a finding.
probe_path="$probe_root/arch/lib/chats/presentation/chat_route_view_model.dart"
stage_probe "manual provider ignore is refused" <<'DART'
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ignore: catch_ui_lints/catch_arch_manual_provider_declaration -- seeded reason
final stateProvider = Provider<int>((ref) => 1);
DART
expect_probe exact catch_arch_invalid_ignore 1

# Firestore stays in the data layer: a repository and the platform Firebase seam
# may hold Firestore types, and platform/errors may read FirebaseException.
probe_path="$probe_root/arch/packages/catch_events/lib/data/event_cursor_store.dart"
stage_probe "data layer may use Firestore" <<'DART'
import 'package:cloud_firestore/cloud_firestore.dart';

Future<Object?> read(FirebaseFirestore db) async => (await db.doc('a/b').get()).data();
DART
expect_probe exact catch_arch_firestore_outside_data 0
probe_path="$probe_root/arch/packages/platform/lib/firebase/config_reader.dart"
stage_probe "platform firebase seam may use Firestore" <<'DART'
import 'package:cloud_firestore/cloud_firestore.dart';

Object read(FirebaseFirestore db) => db.doc('config/brand');
DART
expect_probe exact catch_arch_firestore_outside_data 0
probe_path="$probe_root/arch/packages/platform/lib/errors/firebase_failure.dart"
stage_probe "platform errors may read FirebaseException" <<'DART'
import 'package:firebase_core/firebase_core.dart';

bool failed(Object error) => error is FirebaseException;
DART
expect_probe exact catch_arch_firestore_outside_data 0

# The path makes the promise only for bodies, states and widgets/: a screen in the
# same folder may watch, and a legacy body with no marker still may.
probe_path="$probe_root/arch/apps/host/lib/today/today_screen.dart"
stage_probe "new-root screen may watch providers" <<'DART'
import 'package:flutter_riverpod/flutter_riverpod.dart';
DART
expect_probe exact catch_arch_provider_free_boundary 0
probe_path="$probe_root/arch/lib/swipes/presentation/widgets/legacy_body.dart"
stage_probe "legacy body is provider-free only when marked" <<'DART'
import 'package:flutter_riverpod/flutter_riverpod.dart';
DART
expect_probe exact catch_arch_provider_free_boundary 0

# D24. Everything under apps/*/lib and packages/catch_pages/lib holds at zero: no reasoned ignore,
# and every rule a presentation/ folder has. Each entry: repository path, expected
# code, expected count, source on one line (\n expands). No arch/ folder, so the
# layer rules leave these fixtures alone.
new_root_prelude="import 'package:catch_ui/catch_ui.dart';\nimport 'package:cupertino_ui/cupertino_ui.dart';\nimport 'package:material_ui/material_ui.dart';\n"
while IFS='|' read -r zero_path zero_code zero_count zero_source; do
  [[ -z "$zero_path" ]] && continue
  probe_path="$probe_root/$zero_path"
  stage_probe "new root $zero_path $zero_code" <<< "$(printf '%b' "$new_root_prelude$zero_source")"
  expect_probe exact "$zero_code" "$zero_count"
done <<'ZERO'
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|Object read(BuildContext context) => Theme.of(context);
apps/consumer/lib/explore/explore_screen.dart|catch_no_raw_surface_shell|1|Object read(BuildContext context) => Theme.of(context);
packages/catch_pages/lib/welcome/welcome_screen.dart|catch_no_raw_surface_shell|1|Object read(BuildContext context) => Theme.of(context);
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|Object read(BuildContext context) => CupertinoTheme.of(context);
apps/host/lib/today/today_screen.dart|catch_no_raw_text_style|1|const style = TextStyle();
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|const box = BoxDecoration();
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|final box = Container();
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|2|const box = DecoratedBox(decoration: BoxDecoration());
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|const glyph = Icon(IconData(0));
apps/host/lib/today/today_screen.dart|catch_no_raw_surface_shell|1|const hint = Tooltip(message: 'x');
packages/catch_pages/lib/welcome/welcome_screen.dart|catch_no_raw_surface_shell|1|const hint = Tooltip(message: 'x');
apps/host/lib/today/today_screen.dart|catch_text_requires_style|1|const label = Text('x');
apps/host/lib/today/today_screen.dart|catch_text_requires_style|1|const label = Text.rich(TextSpan(text: 'x'));
apps/host/lib/today/today_screen.dart|catch_text_requires_style|1|const label = RichText(text: TextSpan(text: 'x'));
apps/host/lib/today/today_screen.dart|catch_text_requires_style|1|const label = SelectableText('x');
apps/host/lib/today/today_screen.dart|catch_text_requires_style|1|Widget label(BuildContext context) => Text('x', style: CatchTextStyles.bodyM(context));
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|4|const gaps = [SizedBox(height: 8), SizedBox(width: 1), SizedBox(height: 0), SizedBox.square(dimension: 8)];
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|2|SizedBox gap(bool wide) => SizedBox(height: wide ? 8 : 12);
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|1|const pad = Padding(padding: EdgeInsets.all(8));
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|7|const pads = [EdgeInsets.only(top: 8), EdgeInsets.symmetric(horizontal: 1), EdgeInsets.fromLTRB(0, 8, 0, 8), EdgeInsetsDirectional.only(start: 0)];
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|1|const inset = EdgeInsetsGeometry.all(8);
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|1|const column = Column(spacing: 8);
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|1|const row = Row(spacing: 8);
apps/host/lib/today/today_screen.dart|catch_no_raw_ui_spacing|1|const at = Positioned(top: 8, child: SizedBox.shrink());
apps/host/lib/today/today_screen.dart|catch_no_raw_color|1|const clear = Colors.transparent;
apps/host/lib/today/today_screen.dart|catch_no_allow_debt|1|// ignore: catch_ui_lints/catch_no_raw_surface_shell -- a reason\nfinal box = Container();
apps/host/lib/today/today_screen.dart|catch_no_allow_debt|1|// ignore_for_file: catch_ui_lints/catch_no_raw_surface_shell\nfinal box = Container();
apps/host/lib/today/today_screen.dart|catch_no_allow_debt|1|// ignore: catch_ui_lints/catch_no_raw_color -- a reason\nconst tone = Colors.red;
apps/host/lib/today/today_screen.dart|catch_no_allow_debt|1|// spacing:allow: a reason\nconst pad = 1;
apps/host/lib/today/today_screen.dart|catch_no_shell_local_measurement|1|final builder = LayoutBuilder(builder: (context, constraints) => const SizedBox.shrink());
packages/catch_pages/lib/welcome/welcome_screen.dart|catch_no_raw_alpha|1|Color fade(Color tone) => tone.withValues(alpha: 0.2);
apps/host/lib/today/today_screen.dart|catch_no_raw_alpha|1|Color fade(Color tone) => tone.withValues(alpha: 0.2);
ZERO

# Catch UI's own components are where the primitives live: a few rules hold
# for the library's callers, not the library, and the owner files that resolve
# typography, sliders and generated outlines are named exactly. Each entry is
# repository path, code, count and source, as above; a literal value stays raw
# everywhere.
while IFS='|' read -r owner_path owner_code owner_count owner_source; do
  [[ -z "$owner_path" ]] && continue
  probe_path="$probe_root/$owner_path"
  stage_probe "catch_ui owner $owner_path $owner_code $owner_count" <<< "$(printf '%b' "$new_root_prelude$owner_source")"
  expect_probe exact "$owner_code" "$owner_count"
done <<'OWNER'
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_content_dimension|0|BoxConstraints fit(double width) => BoxConstraints.tightFor(width: width);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_content_dimension|2|const fit = BoxConstraints.tightFor(width: 56);
apps/host/lib/today/today_screen.dart|catch_no_raw_content_dimension|1|BoxConstraints fit(double width) => BoxConstraints.tightFor(width: width);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_motion|0|Duration length(int seconds) => Duration(seconds: seconds);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_motion|1|const length = Duration(milliseconds: 120);
apps/host/lib/today/today_screen.dart|catch_no_raw_motion|1|Duration length(int seconds) => Duration(seconds: seconds);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_text_style|0|TextStyle ink(Color color) => TextStyle(color: color, leadingDistribution: TextLeadingDistribution.even);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_text_style|1|TextStyle ink(Color color) => TextStyle(color: color, fontSize: 12);
apps/host/lib/today/today_screen.dart|catch_no_raw_text_style|1|TextStyle ink(Color color) => TextStyle(color: color);
packages/catch_ui/lib/src/primitives/catch_text_variant.dart|catch_no_raw_letter_spacing|0|const style = TextStyle(letterSpacing: 1);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_letter_spacing|1|const style = TextStyle(letterSpacing: 1);
packages/catch_ui/lib/src/components/catch_slider_input.dart|catch_no_raw_button_control|0|Widget slide() => Slider(value: 0, onChanged: (_) {});
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_button_control|1|Widget slide() => Slider(value: 0, onChanged: (_) {});
packages/catch_ui/lib/src/components/catch_checkbox_input.dart|catch_no_raw_material_control|0|Widget tick() => Column(children: [Checkbox(value: false, onChanged: (_) {}), CheckboxListTile(value: false, onChanged: (_) {})]);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_material_control|1|Widget tick() => CheckboxListTile(value: false, onChanged: (_) {});
packages/catch_ui/lib/src/components/catch_dialog.dart|catch_no_raw_material_control|0|Widget ask() => const CupertinoAlertDialog();
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_raw_material_control|2|Widget ask() => const Column(children: [CupertinoAlertDialog(), AlertDialog()]);
apps/host/lib/today/today_screen.dart|catch_no_raw_button_control|2|Widget pick() => Column(children: [RadioListTile<int>(value: 1), DropdownMenu<int>(dropdownMenuEntries: const [])]);
apps/host/lib/today/today_screen.dart|catch_no_raw_material_control|2|Widget list() => const Column(children: [ListTile(), LinearProgressIndicator()]);
packages/catch_ui/lib/src/primitives/catch_loading_indicator.dart|catch_no_raw_material_control|0|Widget wait() => const CircularProgressIndicator();
packages/catch_ui/lib/src/primitives/catch_probe.dart|catch_no_raw_material_control|1|Widget wait() => const CircularProgressIndicator();
apps/host/lib/today/today_screen.dart|catch_no_raw_button_control|2|Widget type() => const Column(children: [CupertinoTextField(), CupertinoSearchTextField()]);
apps/host/lib/today/today_screen.dart|catch_no_raw_material_control|2|Widget wait() => const Column(children: [CircularProgressIndicator(), CircularProgressIndicator.adaptive()]);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_status_strip_is_layout_owned|0|/// Says where [CatchBanner.statuses] goes.\nconst note = 0;
packages/catch_ui/lib/src/components/catch_probe.dart|catch_status_strip_is_layout_owned|1|const strip = CatchBanner.statuses(statuses: []);
packages/catch_ui/lib/src/components/catch_probe.dart|catch_no_low_level_typography_role|0|TextStyle role(BuildContext context) => CatchTextStyles.bodyS(context);
apps/host/lib/today/today_screen.dart|catch_no_low_level_typography_role|1|TextStyle role(BuildContext context) => CatchTextStyles.bodyS(context);
OWNER

# Widgetbook's pages that show a library API by name own the calls they show:
# the type specimen names every text role, and the provider-mounted notice
# host's page mounts the host. Each exception is one exact file; its neighbours keep the
# rule.
while IFS='|' read -r page_path page_code page_count page_source; do
  [[ -z "$page_path" ]] && continue
  probe_path="$probe_root/$page_path"
  stage_probe "widgetbook page $page_path $page_code $page_count" <<< "$(printf '%b' "$new_root_prelude$page_source")"
  expect_probe exact "$page_code" "$page_count"
done <<'PAGE'
widgetbook/lib/foundation/specimens/typography.dart|catch_no_low_level_typography_role|0|TextStyle role(BuildContext context) => CatchTextStyles.bodyS(context);
widgetbook/lib/foundation/specimens/colors.dart|catch_no_low_level_typography_role|1|TextStyle role(BuildContext context) => CatchTextStyles.bodyS(context);
PAGE
probe_path="$probe_root/widgetbook/lib/primitives/notice_provider_use_cases.dart"
stage_probe "widgetbook provider-mounted notice host page" <<'DART'
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:flutter/widgets.dart';
final host = CatchNoticeOverlay(child: const SizedBox());
DART
expect_probe exact catch_notice_host_is_app_owned 0
probe_path="$probe_root/widgetbook/lib/primitives/notice_use_cases.dart"
stage_probe "another widgetbook page keeps the app-owned notice host" <<'DART'
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:flutter/widgets.dart';
final host = CatchNoticeOverlay(child: const SizedBox());
DART
expect_probe exact catch_notice_host_is_app_owned 1

# The launch reel's outlines are its generator's data while their first line
# says so. Nowhere else does the header exempt a file.
probe_path="$probe_root/packages/catch_ui/lib/src/brand/catch_brand_reel_outlines.dart"
stage_probe "generated outlines are the generator's data" <<'DART'
// Generated by tool/branding/probe.py. Do not edit.
import 'package:material_ui/material_ui.dart';

const tone = Colors.red;
DART
expect_probe exact catch_no_raw_color 0
stage_probe "a hand-written file with a generated-looking comment is checked" <<'DART'
import 'package:material_ui/material_ui.dart';

// Generated by tool/branding/probe.py. Do not edit.
const tone = Colors.red;
DART
expect_probe exact catch_no_raw_color 1
probe_path="$probe_root/packages/catch_ui/lib/src/brand/catch_probe_outlines.dart"
stage_probe "another catch_ui file with the generated header is checked" <<'DART'
// Generated by tool/branding/probe.py. Do not edit.
import 'package:material_ui/material_ui.dart';

const tone = Colors.red;
DART
expect_probe exact catch_no_raw_color 1
probe_path="$probe_root/apps/host/lib/today/today_body.dart"
stage_probe "an app file with the generated header is checked" <<'DART'
// Generated by tool/branding/probe.py. Do not edit.
import 'package:material_ui/material_ui.dart';

const tone = Colors.red;
DART
expect_probe exact catch_no_raw_color 1

probe_path="$probe_root/apps/host/lib/today/today_body.dart"
stage_probe "new-root arrangement and tokens stay legal" <<'DART'
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

const namedInset = EdgeInsets.all(CatchSpacing.s4);

class TodayBody extends StatelessWidget {
  const TodayBody({super.key});

  @override
  Widget build(BuildContext context) => Column(
    spacing: CatchSpacing.s2,
    children: [
      Expanded(
        child: Row(
          children: [
            Flexible(
              child: CatchText('x'),
            ),
            CatchIcon(CatchIcons.close),
            CatchTooltip(
              message: 'x',
              child: CatchIcon(CatchIcons.close),
            ),
          ],
        ),
      ),
      SizedBox(height: CatchSpacing.s4),
      SizedBox.shrink(),
      Padding(padding: EdgeInsets.zero),
      Padding(padding: CatchInsets.pageBody),
      Padding(padding: namedInset),
      Stack(
        children: [
          Positioned(top: 0, child: SizedBox.shrink()),
        ],
      ),
      Expanded(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: SizedBox.shrink()),
          ],
        ),
      ),
    ],
  );
}
DART
expect_probe clean

# None of that reaches a legacy folder: its rules and its reasoned ignore stand.
probe_path="$probe_root/lib/hosts/presentation/host_lint_control_screen.dart"
stage_probe "new-root rules stay out of legacy folders" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget control(BuildContext context) {
  final theme = Theme.of(context);
  return Column(
    spacing: 8,
    children: [
      const SizedBox(height: 0),
      const Padding(padding: EdgeInsets.only(top: 0)),
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
      ColoredBox(color: theme.cardColor),
      const Icon(IconData(0)),
      const Tooltip(message: 'x'),
    ],
  );
}
DART
expect_probe exact catch_no_raw_ui_spacing 0
expect_probe exact catch_no_allow_debt 0
expect_probe exact catch_no_raw_surface_shell 0

# Every file under packages/catch_pages/lib holds the new-root rules: no list keeps the rules
# of a legacy path for it (the carried list is retired), so the two screens
# that predated D24 take no drawing ignore and the scan holds them to all of it.
probe_path="$probe_root/packages/catch_pages/lib/startup/splash_screen.dart"
stage_probe "a pre-D24 screen takes no reasoned drawing ignore" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget splash(BuildContext context) {
  final theme = Theme.of(context);
  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
  return ColoredBox(color: theme.cardColor);
}
DART
expect_probe exact catch_no_allow_debt 1
stage_probe "the scan holds a pre-D24 screen to every rule" <<'DART'
import 'package:material_ui/material_ui.dart';

Color fade(Color tone) => tone.withValues(alpha: 0.2);
const glyph = IconButton(onPressed: null, iconSize: 30, icon: SizedBox.shrink());
const label = Text('x');
DART
expect_probe exact catch_no_raw_alpha 1
expect_probe exact catch_no_raw_icon_size 1
expect_probe exact catch_text_requires_style 1
probe_path="$probe_root/packages/catch_pages/lib/celebration/celebration_screen.dart"
stage_probe "the redrawn celebration folder holds at zero" <<'DART'
import 'package:material_ui/material_ui.dart';

Object read(BuildContext context) => Theme.of(context);
Color fade(Color tone) => tone.withValues(alpha: 0.2);
DART
expect_probe exact catch_no_raw_surface_shell 1
expect_probe exact catch_no_raw_alpha 1

# A file the Phase 4 codemod moved from a legacy path holds the rules of where
# it is now; arch/ lets the layer rules place the fixtures too.
probe_path="$probe_root/arch/apps/host/lib/moved/drawn_screen.dart"
stage_probe "a moved file takes no reasoned drawing ignore" <<'DART'
import 'package:material_ui/material_ui.dart';

Widget panel(BuildContext context) {
  final theme = Theme.of(context);
  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
  return ColoredBox(color: theme.cardColor);
}
DART
expect_probe exact catch_no_allow_debt 1
probe_path="$probe_root/arch/apps/host/lib/moved/themed_screen.dart"
stage_probe "a moved file holds the screen rules" <<'DART'
import 'package:material_ui/material_ui.dart';

Object read(BuildContext context) => Theme.of(context);
DART
expect_probe exact catch_no_raw_surface_shell 1
probe_path="$probe_root/arch/apps/host/lib/moved/shared_body.dart"
stage_probe "a moved body holds the layer and provider-free rules" <<'DART'
import 'package:flutter_riverpod/flutter_riverpod.dart';

int rows(WidgetRef ref) => 1;
DART
# One for the Riverpod import, one for the WidgetRef.
expect_probe exact catch_arch_provider_free_boundary 2
expect_probe exact catch_arch_widget_ref_parameter 1
probe_path="$probe_root/arch/apps/host/lib/moved/seam_screen.dart"
stage_probe "a moved file takes no reasoned layer exception" <<'DART'
// ignore: catch_ui_lints/catch_arch_cross_feature_presentation_import -- seeded reason
import 'package:catch_dating_app/explore/presentation/explore_screen.dart';

const Type screen = ExploreScreen;
DART
expect_probe exact catch_arch_invalid_ignore 2

# Outside lib/ and apps/*/lib/ the rules place nothing.
probe_path="$probe_root/arch/packages/catch_ui/lib/src/ignored.dart"
stage_probe "architecture rules skip other packages" <<'DART'
const Object? value = null;
DART
expect_probe exact catch_arch_unmapped_file 0

node tool/lib/lint_probe_batch.mjs "$probe_root" "$probe_manifest" "$dart_bin"

# A fixture above stands for its path, so it cannot show that the plugin reaches
# the app packages at all. If apps/* left the root analysis, this one reads clean
# and fails here. Its own analyzer run: mixing it with the fixtures above in one
# command can load no plugin and report nothing.
real_app_probe="$real_app_probe_root/seeded_body.dart"
real_app_manifest="$probe_root/real_app_expectations.tsv"
mkdir -p "$real_app_probe_root"
cat >"$real_app_probe" <<'DART'
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Widget seeded(BuildContext context) => Column(
  spacing: 8,
  children: [
    const Text('x', style: TextStyle()),
    const SizedBox(height: 8),
    const Padding(padding: EdgeInsets.all(8)),
    ColoredBox(color: Theme.of(context).cardColor),
    const DecoratedBox(decoration: BoxDecoration()),
    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- seeded reason
    Container(),
  ],
);
DART
{
  printf '%s\tcase\t%s\t0\n' "$real_app_probe" "real apps/host/lib file"
  while read -r real_code real_count; do
    printf '%s\texact\t%s\t%s\n' "$real_app_probe" "$real_code" "$real_count"
  done <<'REAL'
catch_no_raw_text_style 1
catch_text_requires_style 1
catch_no_raw_surface_shell 4
catch_no_raw_ui_spacing 3
catch_no_allow_debt 1
catch_arch_provider_free_boundary 1
REAL
} >"$real_app_manifest"
node tool/lib/lint_probe_batch.mjs "$real_app_probe_root" "$real_app_manifest" "$dart_bin"
