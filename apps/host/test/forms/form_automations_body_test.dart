import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automations_body.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a form lists its rules, presets and run outcomes', (
    tester,
  ) async {
    final edited = <String>[];
    final presets = <HostFormAutomationActionKind>[];
    var more = 0;
    await _pump(
      tester,
      HostFormAutomationsBody(
        formId: 'form_1',
        data: CatchData.ready(
          HostFormAutomationsState(rules: [_rule], runs: [_run], hasMore: true),
        ),
        sources: null,
        onEdit: (rule) => edited.add(rule.ruleId),
        onPreset: presets.add,
        onLoadMore: () => more++,
      ),
    );

    expect(find.text('Welcome new applicants'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('automation-edit-rule_1')));
    expect(edited, ['rule_1']);

    // The rule already tells the team, so only the other starter is offered.
    expect(
      find.byKey(const ValueKey('automation-preset-notifyTeam')),
      findsNothing,
    );
    final contact = find.byKey(
      const ValueKey('automation-preset-createCrmContact'),
    );
    await ensureCentered(tester, contact);
    await tester.tap(contact);
    expect(presets, [HostFormAutomationActionKind.createCrmContact]);

    expect(find.textContaining('Attempt 2', findRichText: true), findsWidgets);
    expect(
      find.textContaining('Webhook down', findRichText: true),
      findsWidgets,
    );
    final runsMore = find.byKey(const ValueKey('automation-runs-more'));
    await ensureCentered(tester, runsMore);
    await tester.tap(runsMore);
    expect(more, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty form says so and still offers presets', (tester) async {
    await _pump(
      tester,
      HostFormAutomationsBody(
        formId: 'form_1',
        data: const CatchData.ready(
          HostFormAutomationsState(
            rules: [],
            runs: [],
            hasMore: false,
            adding: HostFormAutomationActionKind.createCrmContact,
            presetFailure: (
              'offline',
              kind: HostFormAutomationActionKind.notifyTeam,
            ),
          ),
        ),
        sources: null,
        onEdit: (_) {},
        onPreset: (_) {},
        onLoadMore: () {},
      ),
    );
    expect(find.textContaining('No automations yet'), findsOneWidget);
    CatchButton preset(String kind) =>
        tester.widget(find.byKey(ValueKey('automation-preset-$kind')));
    expect(preset('createCrmContact').status, CatchButtonStatus.loading);
    expect(preset('notifyTeam').onPressed, isNull, reason: 'one at a time');
    final failure = tester.getRect(find.byType(CatchLocalizedErrorBanner));
    final failed = find.byKey(const ValueKey('automation-preset-notifyTeam'));
    expect(failure.bottom, lessThanOrEqualTo(tester.getRect(failed).top));
  });
}

Future<void> _pump(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(child: CatchScreen(body: body)),
    ),
  );
  await pumpFeatureUi(tester);
}

final _rule = HostFormAutomationRule(
  ruleId: 'rule_1',
  organizerId: 'org_1',
  formId: 'form_1',
  name: 'Welcome new applicants',
  enabled: true,
  revision: 2,
  trigger: HostFormAutomationTrigger.responseSubmitted,
  delayMinutes: 30,
  condition: null,
  actions: const [
    HostFormAutomationAction(
      actionId: 'a1',
      kind: HostFormAutomationActionKind.notifyTeam,
      tagId: null,
      eventId: null,
      webhookUrl: null,
      webhookSecretConfigured: false,
      channel: null,
    ),
  ],
  updatedAt: DateTime(2026, 9, 3),
);

final _run = HostFormAutomationRun(
  runId: 'run_1',
  ruleId: 'rule_1',
  ruleRevision: 2,
  responseId: 'response_1',
  eventKind: 'submitted',
  status: HostFormAutomationRunStatus.partiallyFailed,
  attemptCount: 2,
  actionResults: const [
    {'kind': 'notifyTeam', 'status': 'succeeded'},
  ],
  errorMessage: 'Webhook down',
  createdAt: DateTime(2026, 9, 3, 10),
  completedAt: null,
);
