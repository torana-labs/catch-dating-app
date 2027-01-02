import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('Dart rejects a row of no kind, and retired row APIs', () async {
    final parent = Directory('tool/catch_ui_lints_probe')
      ..createSync(recursive: true);
    final folder = parent.createTempSync('row-api.');
    addTearDown(() => folder.deleteSync(recursive: true));
    final cases = <String, ({String source, String? error})>{
      // Every row says what it is for; the one they are drawn with is the
      // kit's own.
      'valid': (
        source:
            "final row = ui.CatchLinkRow(title: 'People', onTap: () {}); final section = ui.CatchSection(children: [row]);",
        error: null,
      ),
      'shared_row': (
        source: 'final row = ui.CatchIndexRow;',
        error: 'UNDEFINED_PREFIXED_NAME',
      ),
      'widget_action': (
        source:
            "final row = ui.CatchFactRow(label: 'Event', value: null, action: const Text('Open'));",
        error: 'ARGUMENT_TYPE_NOT_ASSIGNABLE',
      ),
      'external_buttons': (
        source: 'class ForeignEnd implements ui.CatchRowEndButtons {}',
        error: 'INVALID_USE_OF_TYPE_OUTSIDE_LIBRARY',
      ),
      'retired_section_rows': (
        source: 'final section = ui.CatchSection.rows(children: const []);',
        error: 'UNDEFINED_METHOD',
      ),
      // The person row that was retired took any widget in front and at its
      // end. The one R6 names draws the picture and the end itself.
      'person_row': (
        source: "final row = ui.CatchPersonRow(name: 'Asha Rao');",
        error: null,
      ),
      for (final slot in ['leading', 'end'])
        'person_row_$slot': (
          source:
              "final row = ui.CatchPersonRow(name: 'Asha Rao', $slot: const Text('A'));",
          error: 'UNDEFINED_NAMED_PARAMETER',
        ),
      for (final name in [
        'CatchRecordRow',
        'CatchPersonLayout',
        'CatchRecordLayout',
      ])
        'retired_$name': (
          source: 'final row = ui.$name;',
          error: 'UNDEFINED_PREFIXED_NAME',
        ),
    };
    final files = <String>[];
    for (final entry in cases.entries) {
      final file = File('${folder.path}/${entry.key}.dart');
      file.writeAsStringSync(
        "import 'package:catch_ui/catch_ui.dart' as ui;\nimport 'package:material_ui/material_ui.dart';\n${entry.value.source}\n",
      );
      files.add(file.absolute.path);
    }
    final executable = Platform.resolvedExecutable;
    final dart = executable.contains('flutter_tester')
        ? File.fromUri(
            Uri.file(executable).resolve('../../../dart-sdk/bin/dart'),
          ).path
        : executable;
    // Keep this compiler probe independent of plugin startup. Required
    // workspace analysis and smoke gates exercise the plugins separately.
    final result = await Process.run(dart, [
      'analyze',
      '--format',
      'machine',
      '--no-plugins',
      ...files,
    ]);
    final output = '${result.stdout}\n${result.stderr}';
    expect(
      output,
      isNot(contains('An error occurred while executing an analyzer plugin')),
    );
    for (final entry in cases.entries) {
      final errors = output
          .split('\n')
          .where(
            (line) =>
                line.startsWith('ERROR|') &&
                line.contains('/${entry.key}.dart|'),
          )
          .toList();
      if (entry.value.error == null) {
        expect(errors, isEmpty, reason: output);
      } else {
        expect(
          errors.any((line) => line.contains('|${entry.value.error}|')),
          isTrue,
          reason: '${entry.key}: $output',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
