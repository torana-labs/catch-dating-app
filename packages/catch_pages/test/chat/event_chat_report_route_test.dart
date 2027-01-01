import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/data/event_chat_signals.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_chat_controller_test.dart' as fixtures;
import 'event_chat_message_actions_controller_test.dart' show messagePage;
import 'event_chat_signal_fake.dart';

/// Takes every action at once; the first [failures] get no answer.
class _Repository extends fixtures.Repository {
  _Repository(this.failures);

  int failures;
  final actions = <(EventChatSafetyAction, String?, String)>[];

  @override
  Future<void> actOnMessage(
    String uid,
    String eventId,
    String messageId,
    EventChatSafetyAction action,
    String? reasonCode,
    String requestId,
  ) async {
    actions.add((action, reasonCode, requestId));
    if (failures-- > 0) throw StateError('No answer');
  }
}

/// The chat as a phone opens it: its own controller, on the navigator its
/// sheets open on too.
Future<_Repository> _open(WidgetTester tester, {int failures = 0}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  final repository = _Repository(failures)..currentPage = messagePage();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((_) => Stream.value('person')),
        eventChatRepositoryProvider.overrideWithValue(repository),
        eventChatSignalSourceProvider.overrideWithValue(FakeEventChatSignals()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => CatchNoticeOverlay(child: child!),
        home: const EventChatScreen(eventId: 'event'),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return repository;
}

Future<void> _choose(WidgetTester tester, String action) async {
  await tester.tap(findByTooltip('Message actions'));
  await pumpFeatureUi(tester);
  await tester.tap(find.text(action));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('a report leaves the phone, also after a lost answer', (
    tester,
  ) async {
    final repository = await _open(tester, failures: 1);
    await _choose(tester, 'Report message');
    final row = find.byKey(
      const ValueKey<PersonReportReason>(PersonReportReason.threats),
    );
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pump();
    final send = find.byKey(PersonReportSheet.sendKey);
    await tester.tap(send);
    await pumpFeatureUi(tester);
    expect(repository.actions, hasLength(1));
    expect(find.byType(PersonReportSheet), findsOneWidget);

    await tester.tap(send);
    await pumpFeatureUi(tester);
    expect(find.byType(PersonReportSheet), findsNothing);
    expect(repository.actions.map((sent) => (sent.$1, sent.$2)), [
      (EventChatSafetyAction.report, 'threats'),
      (EventChatSafetyAction.report, 'threats'),
    ]);
    expect(
      repository.actions.map((sent) => sent.$3).toSet(),
      hasLength(1),
      reason: 'the second try is the same report',
    );
    expect(find.text('Welcome'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('blocking someone leaves the phone once confirmed', (
    tester,
  ) async {
    final repository = await _open(tester);
    await _choose(tester, 'Block this person');
    expect(repository.actions, isEmpty);
    await tester.tap(find.widgetWithText(CatchButton, 'Block this person'));
    await pumpFeatureUi(tester);
    expect(repository.actions.map((sent) => sent.$1), [
      EventChatSafetyAction.block,
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
