import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _refused = PermissionException('no');

Future<String> _pump(
  WidgetTester tester,
  Widget sheet, {
  Object error = _refused,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: sheet),
    ),
  );
  return appErrorMessage(
    error,
    l10n: tester.element(find.byWidget(sheet)).l10n,
    context: AppErrorContext.event,
  );
}

void main() {
  testWidgets('a save nobody can confirm says why', (tester) async {
    var retries = 0;
    final reason = await _pump(
      tester,
      EventAssistanceDecisionSheet(
        const [],
        title: 'Guest help',
        phase: EventAssistancePhase.retryRequired,
        error: _refused,
        onRetry: () => retries++,
        onReload: () {},
        onDone: () {},
      ),
    );
    expect(find.textContaining('not sure this was saved'), findsOneWidget);
    expect(find.textContaining(reason), findsOneWidget);
    await tester.tap(find.text('Save it again'));
    expect(retries, 1);
  });

  testWidgets('a reason that only says to try again is left out', (
    tester,
  ) async {
    final reason = await _pump(
      tester,
      EventAssistanceDecisionSheet(
        const [],
        title: 'Guest help',
        phase: EventAssistancePhase.retryRequired,
        error: StateError('lost'),
        onRetry: () {},
        onReload: () {},
        onDone: () {},
      ),
      error: StateError('lost'),
    );
    expect(find.textContaining('not sure this was saved'), findsOneWidget);
    expect(find.textContaining(reason), findsNothing);
  });

  testWidgets('another practice change says why it failed', (tester) async {
    Widget pending(EventAssistancePhase phase, String action) =>
        EventRehearsalPendingSheet(
          title: 'Who reached this stop',
          phase: phase,
          error: _refused,
          canDismiss: true,
          actionLabel: action,
          onAction: () {},
        );
    final reason = await _pump(
      tester,
      pending(EventAssistancePhase.retryRequired, 'Save it again'),
    );
    expect(find.text(reason), findsOneWidget);
    expect(
      find.textContaining('Finish the change you started'),
      findsOneWidget,
    );

    // Refused for good: there is nothing left to finish.
    await _pump(
      tester,
      pending(EventAssistancePhase.refreshRequired, 'Reload'),
    );
    expect(find.text(reason), findsOneWidget);
    expect(find.textContaining('Finish the change you started'), findsNothing);
  });
}
