import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('explanatory production choices route through optionCards', () {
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
        reason: '$type has per-option descriptions and must use optionCards.',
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

    // In a form these three are boxes that open a list. Each option still
    // says what it does there, under its name.
    final defaultsStep = repoFile(
      'apps/host/lib/organizer/edit/organizer_host_defaults_step.dart',
    ).readAsStringSync();
    for (final (source, type) in [
      (structureEditor, 'EventSuccessUnitKind'),
      (structureEditor, 'bool'),
      (defaultsStep, 'EventAdmissionDefaultPreset'),
    ]) {
      final field = source.split('CatchChoiceField<$type>(');
      expect(field, hasLength(2), reason: '$type is picked from one box.');
      final options = field[1].split('onChanged:').first;
      expect(
        'sublabel:'.allMatches(options).length,
        'CatchSelectionMenuItem('.allMatches(options).length,
        reason: 'Every option of $type explains itself in the list.',
      );
    }

    expect(
      RegExp(
        r'CatchField<[^>]+>\.optionCards',
      ).allMatches(productionSource).length,
      // The others became fields of their own; the checks above and below hold
      // those to the same explanations.
      greaterThanOrEqualTo(3),
      reason: 'The other three explanatory selectors stay option cards.',
    );
    expect(
      repoFile(
        'apps/host/lib/create/widgets/edit_event_policy_section.dart',
      ).readAsStringSync(),
      allOf(
        contains('sublabel: option.description(l10n)'),
        contains('support: policyFor(option).attendeeSummary'),
      ),
      reason: 'Who can come and refunds explain each option.',
    );
  });
}
