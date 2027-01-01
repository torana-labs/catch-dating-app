import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('choices that need explaining are cards, not chips', () {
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
        reason: '$type has per-option descriptions and must be choice cards.',
      );
    }

    // Each of these options says what it means, so they stand in view with
    // their sentence, not behind a drop-down.
    for (final editor in const [
      'event_success_structure_config_editor',
      'event_success_questionnaire_config_editor',
      'event_success_setup_body',
    ]) {
      final source = repoFile(
        'apps/host/lib/live/assistance/$editor.dart',
      ).readAsStringSync();
      final cards = source.split('CatchChoiceRow(').skip(1).toList();
      expect(cards, isNotEmpty, reason: '$editor asks with rows.');
      for (final card in cards) {
        expect(
          card.split('onTap:').first,
          contains('support:'),
          reason: '$editor explains every option in its row.',
        );
      }
    }

    // In a form this one is a box that opens a list. Each option still says
    // what it does there, under its name.
    final defaultsStep = repoFile(
      'apps/host/lib/organizer/edit/organizer_host_defaults_step.dart',
    ).readAsStringSync();
    for (final (source, type) in [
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
