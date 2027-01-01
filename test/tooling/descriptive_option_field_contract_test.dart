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

    // Each of these options says what it means, so they stand as cards with
    // their sentence in view, not behind a drop-down.
    for (final editor in const [
      'event_success_structure_config_editor',
      'event_success_questionnaire_config_editor',
      'event_success_setup_body',
    ]) {
      final source = repoFile(
        'apps/host/lib/live/assistance/$editor.dart',
      ).readAsStringSync();
      final cards = source
          .split('CatchChoiceTile(')
          .skip(1)
          .where((card) => card.contains('CatchChoiceTileVariant.row'))
          .toList();
      expect(cards, isNotEmpty, reason: '$editor asks with cards.');
      for (final card in cards) {
        expect(
          card.split('onTap:').first,
          contains('subtitle:'),
          reason: '$editor explains every option on its card.',
        );
      }
    }
  });
}
