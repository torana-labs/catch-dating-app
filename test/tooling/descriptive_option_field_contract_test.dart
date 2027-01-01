import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('choices that explain themselves never lose their explanations', () {
    // Host screens live in the Host app package since the cycle wave.
    final dartFiles = [
      for (final root in const ['packages/catch_pages/lib', 'apps/host/lib'])
        ...repoDirectory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart')),
    ];
    final productionSource = dartFiles
        .map((file) => file.readAsStringSync())
        .join('\n');

    for (final type in const [
      'EventAdmissionDefaultPreset',
      'EventAdmissionPreset',
      'EventCancellationPolicyId',
      'EventSuccessUnitKind',
      '_QuestionnaireMode',
    ]) {
      expect(
        productionSource,
        isNot(contains('CatchField<$type>.choices')),
        reason: '$type has a description per option, which chips can’t show.',
      );
    }

    final structureEditor = repoFile(
      'apps/host/lib/live/assistance/event_success_structure_config_editor.dart',
    ).readAsStringSync();
    expect(
      structureEditor,
      isNot(
        matches(
          RegExp(
            r'CatchField<bool>\.choices\s*\(\s*title:\s*value\.unitKind\.countLabel',
            multiLine: true,
          ),
        ),
      ),
      reason: 'Auto and Fixed need their own explanatory option cards.',
    );

    final questionnaireEditor = repoFile(
      'apps/host/lib/live/assistance/event_success_questionnaire_config_editor.dart',
    ).readAsStringSync();
    expect(
      questionnaireEditor,
      contains('CatchField<String>.optionCards('),
      reason: 'Question-set templates expose a subtitle per option.',
    );
  });
}
