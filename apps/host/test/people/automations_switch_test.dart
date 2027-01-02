import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automation_editor.dart';
import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

void main() {
  testWidgets('Add opens the form that makes an automatic message', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: hostPeopleCaptureOverrides(),
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: hostAutomationsCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.ensureVisible(find.text('Add an automatic message'));
    await tester.tap(find.text('Add an automatic message'));
    await pumpFeatureUi(tester);
    final editor = find.byType(HostFormAutomationEditor);
    expect(editor, findsOneWidget);
    expect(tester.widget<HostFormAutomationEditor>(editor).initialRule, isNull);
  });

  for (final leaves in [false, true]) {
    testWidgets('two quick taps end on the second one'
        '${leaves ? ', also after leaving' : ''}', (tester) async {
      final commands = _Commands();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...hostPeopleCaptureOverrides(),
            hostAutomationsCommandsProvider.overrideWithValue(commands),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ValueListenableBuilder(
              valueListenable: commands.left,
              builder: (_, left, _) =>
                  left ? const SizedBox() : hostAutomationsCapture(),
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      final rule = automationsState.keepingPeople.first;
      final row = find.byKey(ValueKey('host-automation-${rule.ruleId}'));
      await tester.ensureVisible(row);

      await tester.tap(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      expect(commands.sent, [(!rule.enabled, rule.revision)]);

      commands.left.value = leaves;
      await tester.pump();
      commands.answer.complete();
      await pumpFeatureUi(tester);
      expect(commands.sent, [
        (!rule.enabled, rule.revision),
        (rule.enabled, rule.revision + 1),
      ]);
    });
  }
}

/// Keeps the first change waiting for [answer].
class _Commands extends Fake implements HostAutomationsCommands {
  final answer = Completer<void>();
  final left = ValueNotifier(false);
  final sent = <(bool, int)>[];

  @override
  Future<HostFormAutomationRule> setEnabled({
    required HostFormAutomationRule rule,
    required bool enabled,
  }) async {
    sent.add((enabled, rule.revision));
    await answer.future;
    return HostFormAutomationRule(
      ruleId: rule.ruleId,
      organizerId: rule.organizerId,
      formId: rule.formId,
      name: rule.name,
      enabled: enabled,
      revision: rule.revision + 1,
      trigger: rule.trigger,
      condition: rule.condition,
      actions: rule.actions,
      updatedAt: rule.updatedAt,
    );
  }
}
