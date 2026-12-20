import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:catch_ui_lints/src/architecture_context_map.dart';
import 'package:catch_ui_lints/src/architecture_findings.dart';
import 'package:catch_ui_lints/src/architecture_provider_free.dart';
import 'package:catch_ui_lints/src/migration_scope.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every architecture finding code in [source] at [path], the refused
/// exceptions included.
List<String> _arch(String path, String source) {
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  final findings = [
    ...dependencyDirectionFindings(
      relativePath: path,
      source: source,
      unit: unit,
    ),
    ...providerFreeFindings(relativePath: path, source: source, unit: unit),
  ];
  return [
    for (final finding in [
      ...findings,
      ...ignorePolicyFindings(
        relativePath: path,
        source: source,
        unit: unit,
        findings: findings,
      ),
    ])
      finding.code,
  ];
}

void main() {
  _movedFileTests();

  test('no file keeps the rules of a legacy path', () {
    // The carried list held moved screens to their legacy path's rules until
    // their redraw. The last entry left in December 2026: every file under a
    // new root now meets the new-root rules, and a move that could not would
    // stop in tool/architecture/move_screens.mjs --plan.
    expect(
      File('tool/architecture/carried_screens.json').existsSync(),
      isFalse,
    );
  });

  test(
    'the new roots are the app packages, packages/catch_pages/lib and the redrawn '
    'host destinations',
    () {
      for (final file in const [
        'apps/host/lib/main.dart',
        'apps/consumer/lib/explore/widgets/row.dart',
        'packages/catch_pages/lib/welcome/welcome_body.dart',
        'apps/host/lib/today/host_today_body.dart',
        'apps/host/lib/create/create_basics_body.dart',
        'apps/host/lib/onboarding/sign_in_body.dart',
        'apps/host/lib/door/door_body.dart',
        'apps/host/lib/insights/host_insights_body.dart',
        'apps/host/lib/live/live_body.dart',
        'apps/host/lib/organizer/organizer_body.dart',
        'apps/host/lib/people/people_body.dart',
        'apps/host/lib/forms/forms_body.dart',
        'apps/host/lib/programs/staff/staff_door_body.dart',
        'apps/host/lib/programs/planner/program_body.dart',
        'tool/catch_ui_lints_probe/run.x/1/apps/host/lib/a.dart',
        'tool/catch_ui_lints_probe/run.x/1/arch/packages/catch_pages/lib/a/a.dart',
      ]) {
        expect(newRootPath(file), isTrue, reason: file);
      }
      for (final file in const [
        'lib/hosts/presentation/host_screen.dart',
        'lib/hosts/todayish/a.dart',
        'lib/hosts/doorway/a.dart',
        'packages/platform/lib/pages/a.dart',
        'apps/host/test/a.dart',
        'apps/lib/a.dart',
        'packages/catch_ui/lib/pages/a.dart',
        'tool/catch_ui_lints_probe/run.x/1/lib/hosts/presentation/a.dart',
      ]) {
        expect(newRootPath(file), isFalse, reason: file);
      }
    },
  );

  test('zero drawing leaves out generated code', () {
    final root = Directory.systemTemp.createTempSync('catch-new-root-');
    addTearDown(() => root.deleteSync(recursive: true));
    Directory('${root.path}/.git').createSync();
    bool zero(String relative) => newRootSourcePath('${root.path}/$relative');

    expect(zero('apps/host/lib/today/today_body.dart'), isTrue);
    expect(zero('apps/host/lib/today/today_view_model.g.dart'), isFalse);
    expect(zero('apps/host/lib/today/today.freezed.dart'), isFalse);
    expect(
      zero('packages/catch_pages/lib/celebration/celebration_effects.dart'),
      isTrue,
    );
    expect(zero('lib/hosts/presentation/host_screen.dart'), isFalse);
    expect(zero('apps/host/lib/today/host_today_screen.dart'), isTrue);
    expect(zero('apps/host/lib/today/host_today_controller.g.dart'), isFalse);
    expect(zero('apps/host/lib/create/create_screen.dart'), isTrue);
    expect(zero('apps/host/lib/organizer/organizer_screen.dart'), isTrue);
    expect(zero('apps/host/lib/events/manage/host_event_screen.dart'), isTrue);
    expect(
      zero(
        'tool/catch_ui_lints_probe/run.x/1/apps/host/lib/events/manage/'
        'host_event_screen.dart',
      ),
      isTrue,
      reason: 'a fixture stands for the path under its run folder',
    );
  });
}

void _movedFileTests() {
  group('a moved file holds the rules of where it now is', () {
    const moved = 'apps/host/lib/events/manage/host_event_widget.dart';

    test('placeSource places it under its app', () {
      expect(placeSource(moved), (
        root: 'app',
        owner: 'apps/host/events',
        layer: 'presentation',
      ));
    });

    test('the new roots refuse a reasoned exception', () {
      const source =
          '// ignore: catch_ui_lints/catch_arch_cross_feature_presentation_import -- seam\n'
          "import 'package:catch_dating_app/events/presentation/event_tile.dart';\n";
      expect(_arch(moved, source), [
        ArchitectureCodes.invalidIgnore,
        ArchitectureCodes.invalidIgnore,
      ], reason: 'a clean root refuses it, and nothing reports it there');
    });

    test('its layer and provider-free rules hold', () {
      const helper =
          "import 'package:flutter_riverpod/flutter_riverpod.dart';\n"
          'int read(WidgetRef ref) => 1;\n';
      const body = 'apps/host/lib/events/manage/host_event_body.dart';
      expect(
        _arch(body, helper),
        containsAll([
          ArchitectureCodes.widgetRefParameter,
          ArchitectureCodes.providerFreeBoundary,
        ]),
      );
    });
  });
}
