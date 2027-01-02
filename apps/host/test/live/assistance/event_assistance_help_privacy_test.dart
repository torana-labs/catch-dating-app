import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/domain/event_assistance_case_managers.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/event_success/event_assistance_help_queue_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_assistance_help_widget_fixtures.dart';

void main() {
  testWidgets(
    'new source redaction and access loss override a frozen help review',
    (tester) async {
      final repository = HelpUiLive();
      final query = helpQueueQuery();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
            eventAssistanceCasesRepositoryProvider.overrideWith(
              (ref) => repository,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: EventAssistanceHelpSheet(
                scope: helpQueuePage('initial').cases.single.scope,
                query: query,
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await pumpFeatureUi(tester);
      }

      await tap(find.byKey(const ValueKey('help.choose.take')));
      await tap(find.byKey(const ValueKey('help.confirm')));
      repository.writes.single.result.completeError(
        const NetworkException('unavailable', 'Offline'),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Alex Morgan'), findsOneWidget);
      final raw = helpQueueFixture('initial');
      final view = (raw['views']! as List).single as Map;
      final data = view['data']! as Map;
      // The source change reaches the open listener as a newer evaluation.
      data['evaluatedAt'] = (data['evaluatedAt']! as int) + 5000;
      (data['view']! as Map).addAll(<String, Object?>{
        'availability': 'sourceChanged',
        'attendeeId': null,
        'displayName': null,
        'canChange': false,
        'sourceHash': 'b' * 64,
        'assignment': {'kind': 'unavailable'},
      });
      repository.pageOverride = raw;
      repository.deliverToListeners();
      await pumpFeatureUi(tester);
      expect(find.text('Alex Morgan'), findsNothing);
      expect(find.text('We can’t show this guest'), findsOneWidget);
      expect(find.text('Save it again'), findsOneWidget);
      repository.readError = const PermissionException('Access removed.');
      repository.deliverToListeners();
      await pumpFeatureUi(tester);
      expect(find.byType(EventAssistanceHelpForm), findsNothing);
      expect(find.text('Alex Morgan'), findsNothing);
      expect(repository.writes.length, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('indistinguishable manager names cannot form a handoff', (
    tester,
  ) async {
    final page = helpQueuePage('initial');
    final options = AssistanceCaseManagerOptions.fromJson({
      'actorUid': 'host-1',
      'managers': [
        {'uid': 'host-1', 'displayName': 'Sam'},
        {'uid': 'host-2', 'displayName': 'Priya'},
        {'uid': 'host-3', 'displayName': 'Priya'},
        {'uid': 'host-4', 'displayName': null},
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: EventAssistanceHelpForm(
              item: liveHelpItem(page.cases.single),
              actorUid: 'host-1',
              options: options,
              phase: EventAssistancePhase.ready,
              onDecide: (_) => fail('No unambiguous host was selected.'),
              onDone: () {},
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey('help.choose.transfer')),
    );
    await tester.tap(find.byKey(const ValueKey('help.choose.transfer')));
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('help.manager')), findsNothing);
    expect(
      tester
          .widget<CatchButton>(find.byKey(const ValueKey('help.confirm')))
          .onPressed,
      isNull,
    );
    expect(
      find.text(
        'You can choose only hosts who have a name, and no two can have the same one.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
