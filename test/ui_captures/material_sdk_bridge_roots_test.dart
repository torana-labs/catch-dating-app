// test-selection-reads: packages/catch_test_support/lib/, apps/consumer/test/ui_captures/, apps/consumer/integration_test/, apps/host/test/support/, apps/host/test/ui_captures/, apps/host/integration_test/, integration_test/, widgetbook/lib/main.dart
import 'dart:io';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
// The dialog of a package that has not moved to material_ui yet.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Directories and files that build their own app root for tests, captures,
/// goldens or previews. Each root mounts the SDK Material bridge the app root
/// mounts, so a package that still opens SDK Material dialogs draws the same
/// way in them as in the app.
const _harnessRoots = <String>[
  'packages/catch_test_support/lib',
  'apps/consumer/test/ui_captures',
  'apps/consumer/integration_test',
  'apps/host/test/support',
  'apps/host/test/ui_captures',
  'apps/host/integration_test',
  'integration_test',
  'widgetbook/lib/main.dart',
];

/// What an app root's arguments name when it mounts the bridge: the bridge
/// itself, or the shared notice builder that mounts it.
const _bridgeMarkers = <String>[
  'MaterialSdkBridge',
  'catchNoticeOverlayBuilder',
];

final _appRootCall = RegExp(r'\bMaterialApp(?:\.router)?\(');

void main() {
  test('every harness app root mounts the SDK Material bridge', () {
    final missing = <String>[];
    var roots = 0;
    for (final root in _harnessRoots) {
      for (final file in _dartFiles(root)) {
        final source = file.readAsStringSync();
        for (final match in _appRootCall.allMatches(source)) {
          roots++;
          final arguments = _argumentList(source, match.end - 1);
          if (!_bridgeMarkers.any(arguments.contains)) {
            final line = '\n'.allMatches(source.substring(0, match.start));
            missing.add('${_relative(file)}:${line.length + 1}');
          }
        }
      }
    }
    expect(roots, greaterThan(0), reason: 'The scan found no app roots.');
    expect(
      missing,
      isEmpty,
      reason:
          'Mount the bridge with builder: MaterialSdkBridge.builder(...) '
          '(packages/platform/lib/theme/material_sdk_bridge.dart).',
    );
  });

  testWidgets('a capture opens a dialog drawn with the SDK Material', (
    tester,
  ) async {
    final output = Directory.systemTemp.createTempSync('catch-sdk-bridge-');
    addTearDown(() => output.deleteSync(recursive: true));
    await captureCatchWidget(
      tester,
      id: 'sdk-bridge',
      outputDirectory: output,
      themes: const [CaptureTheme.light],
      includeOverlays: true,
      builder: (context) => const Center(child: _Picker()),
      drive: _openCountryList,
      cleanup: _closeCountryList,
    );
  });

  testWidgets('a feature test app opens a dialog drawn with the SDK Material', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: catchNoticeOverlayBuilder,
          home: const Scaffold(body: Center(child: _Picker())),
        ),
      ),
    );
    await _openCountryList(tester);
    await _closeCountryList(tester);
  });
}

/// Opens its dialog with the SDK's Material widgets, as some packages do.
class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => sdk.showDialog<void>(
      context: context,
      builder: (_) => const sdk.AlertDialog(title: Text('Select Country')),
    ),
    child: const Text('Open'),
  );
}

Future<void> _openCountryList(WidgetTester tester) async {
  await tester.tap(find.byType(_Picker));
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
  expect(tester.takeException(), isNull);
  expect(find.text('Select Country'), findsOneWidget);
}

Future<void> _closeCountryList(WidgetTester tester) async {
  final dialogs = find.byType(sdk.Dialog).evaluate();
  if (dialogs.isEmpty) return;
  Navigator.of(dialogs.first, rootNavigator: true).pop();
  await pumpFeatureUi(tester);
}

Iterable<File> _dartFiles(String root) {
  if (root.endsWith('.dart')) {
    final file = repoFile(root);
    expect(file.existsSync(), isTrue, reason: 'Harness root $root is gone.');
    return [file];
  }
  final directory = repoDirectory(root);
  expect(
    directory.existsSync(),
    isTrue,
    reason: 'Harness root $root is gone; update _harnessRoots.',
  );
  return directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .where((file) => !file.path.endsWith('.g.dart'));
}

/// The text of the argument list whose opening parenthesis is at [open].
String _argumentList(String source, int open) {
  var depth = 0;
  for (var index = open; index < source.length; index++) {
    final char = source[index];
    if (char == '(') depth++;
    if (char == ')' && --depth == 0) {
      return source.substring(open, index + 1);
    }
  }
  return source.substring(open);
}

String _relative(File file) {
  final root = '${repoRoot.absolute.path}/';
  final path = file.absolute.path;
  return path.startsWith(root) ? path.substring(root.length) : path;
}
