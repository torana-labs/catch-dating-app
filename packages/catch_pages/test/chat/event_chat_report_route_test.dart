import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/data/event_chat_signals.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_chat_controller_test.dart' as fixtures;
import 'event_chat_message_actions_controller_test.dart' show messagePage;
import 'event_chat_signal_fake.dart';

/// Takes every action at once.
class _Repository extends fixtures.Repository {
  final actions = <(EventChatSafetyAction, EventChatReportReason?)>[];

  @override
  Future<void> actOnMessage(
    String uid,
    String eventId,
    String messageId,
    EventChatSafetyAction action,
    EventChatReportReason? reason,
    String requestId,
  ) async => actions.add((action, reason));
}

/// The chat as a phone opens it: its own controller, on the navigator its
/// sheets open on too.
Future<_Repository> _open(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  final repository = _Repository()..currentPage = messagePage();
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
  testWidgets('a report leaves the phone once its reason is picked', (
    tester,
  ) async {
    final repository = await _open(tester);
    await _choose(tester, 'Report message');
    expect(repository.actions, isEmpty);
    await tester.tap(find.text('Harassment or abuse'));
    await pumpFeatureUi(tester);
    expect(repository.actions, [
      (EventChatSafetyAction.report, EventChatReportReason.harassment),
    ]);
    expect(find.text('Report sent to ${Brand.name}.'), findsOneWidget);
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
