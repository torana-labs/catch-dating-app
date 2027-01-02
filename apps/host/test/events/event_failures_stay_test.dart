import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/events/rehearsal_controller.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/events/rehearsal_screen.dart';
import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_guest_link_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_simulator_body.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_accountability_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';
import '../ui_captures/entries/host_event_share_links.dart';

/// What goes wrong on an event's pages is said where the host pressed, stays
/// until the next try, and never as a message that leaves by itself.
void main() {
  // The practice screens never stop scheduling frames.
  Future<void> settle(WidgetTester tester) async {
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
  }

  Future<void> open(
    WidgetTester tester,
    Widget screen,
    Iterable<Object> overrides,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          ...overrides.cast(),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: screen,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> press(WidgetTester tester, Finder control) async {
    await tester.ensureVisible(control);
    await tester.pump();
    await tester.tap(control);
    await settle(tester);
  }

  final failure = find.byType(CatchLocalizedErrorBanner);

  testWidgets('sharing says each failure by what was pressed', (tester) async {
    var copies = true;
    final links = _Links();
    await open(tester, Builder(builder: hostEventShareLinksCapture.builder), [
      ...hostEventShareLinksCapture.providerOverrides.cast(),
      hostEventManageActionsProvider.overrideWithValue(links),
      clipboardSetterProvider.overrideWithValue(
        (_) async => copies ? throw StateError('no clipboard') : null,
      ),
    ]);
    final copy = find.byKey(const ValueKey('host-event-share-copy'));
    await press(tester, copy);
    expect(failure, findsOneWidget);
    expect(
      tester.getBottomLeft(failure).dy,
      lessThan(tester.getTopLeft(copy).dy),
    );
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    expect(failure, findsOneWidget, reason: 'it stays');
    copies = false;
    await press(tester, copy);
    expect(failure, findsNothing);

    await press(
      tester,
      find.byKey(const ValueKey('host-event-invite-link-qr')),
    );
    await press(tester, find.byKey(const ValueKey('host-event-invite-copy')));
    expect(
      tester.getBottomLeft(failure).dy,
      lessThanOrEqualTo(
        tester
            .getTopLeft(find.byKey(const ValueKey('host-event-invite-link-qr')))
            .dy,
      ),
    );
    expect(
      tester.getTopLeft(failure).dy,
      greaterThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey('host-event-invite-link-instagram')),
            )
            .dy,
      ),
      reason: 'it stands over its own row, not at the top of the list',
    );
    // The next thing works, so nothing says that something went wrong.
    links.failing = false;
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-event-invite-new-label')),
        matching: find.byType(EditableText),
      ),
      'Club noticeboard',
    );
    await tester.pump();
    await press(tester, find.byKey(const ValueKey('host-event-invite-create')));
    expect(links.made, ['Club noticeboard']);
    expect(failure, findsNothing);
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
  });

  testWidgets(
    'a rehearsal that could not end says so over the button',
    (tester) async {
      await open(
        tester,
        const HostRehearsalScreen(organizerId: 'org', sessionId: 'session-1'),
        [
          hostRehearsalControllerProvider(
            'session-1',
          ).overrideWithValue(rehearsalReady()),
          eventRehearsalRepositoryProvider.overrideWithValue(_Rehearsals()),
        ],
      );
      final end = find.text('End practice run');
      await press(tester, end);
      expect(
        tester.getBottomLeft(failure).dy,
        lessThan(tester.getTopLeft(end).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a rehearsal that is over has nothing left to press',
    (tester) async {
      await open(
        tester,
        const HostRehearsalScreen(organizerId: 'org', sessionId: 'session-1'),
        [
          hostRehearsalControllerProvider('session-1').overrideWithValue(
            const HostRehearsalState(status: HostRehearsalStatus.ended),
          ),
        ],
      );
      expect(find.text('This practice run is over.'), findsOneWidget);
      expect(find.text('End practice run'), findsNothing);
      expect(find.text('Open the practice door'), findsNothing);
    },
  );

  testWidgets('practice tools say the newest failure in its own section', (
    tester,
  ) async {
    final repository = _Rehearsals();
    final session = repository.snapshot.session;
    await open(
      tester,
      HostRehearsalPracticeToolsScreen(
        organizerId: session.organizerId,
        sessionId: session.id,
      ),
      [eventRehearsalRepositoryProvider.overrideWithValue(repository)],
    );
    Finder inside(Type section) =>
        find.descendant(of: find.byType(section), matching: failure);
    final run = tester.widget<EventRehearsalRunSection>(
      find.byType(EventRehearsalRunSection),
    );
    run.onControl(EventRehearsalControlAction.advance, null);
    await settle(tester);
    expect(inside(EventRehearsalRunSection), findsOneWidget);

    final recap = tester.widget<EventRehearsalRecapSection>(
      find.byType(EventRehearsalRecapSection),
    );
    recap.onExport();
    await settle(tester);
    expect(inside(EventRehearsalRecapSection), findsOneWidget);
    expect(inside(EventRehearsalRunSection), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _Links extends Fake implements HostEventManageActions {
  bool failing = true;
  final made = <String>[];

  @override
  Future<String> copyInviteLink({
    required Event event,
    required String inviteCode,
    required EventInviteLink link,
  }) async => failing ? throw StateError('offline') : link.label;

  @override
  Future<String> createInviteLink({
    required Event event,
    required String inviteCode,
    required HostInviteLinkDraft draft,
  }) async {
    made.add(draft.label);
    return draft.label;
  }
}

/// A rehearsal that shows, and refuses every command.
class _Rehearsals extends Fake implements EventRehearsalRepository {
  final snapshot = practiceVisitSnapshot();

  @override
  Stream<EventRehearsalBootstrap> watch(String sessionId) =>
      Stream.value(snapshot);

  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => snapshot;

  @override
  Future<EventRehearsalBootstrap> complete(String sessionId) async =>
      throw StateError('offline');

  @override
  Future<Map<Object?, Object?>> exportReproduction(String sessionId) async =>
      throw StateError('offline');

  @override
  Future<EventRehearsalBootstrap> control({
    required EventRehearsalSession session,
    required EventRehearsalControlAction action,
    required String clientActionId,
    int? minutes,
  }) async => throw StateError('offline');
}
