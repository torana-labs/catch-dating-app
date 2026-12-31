import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kept_drafts.dart';
import '../support/organizer/organizer_fixtures.dart';
import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

/// Text typed into a page and not sent is there when the page opens again,
/// and gone once it was sent or thrown away.
void main() {
  late MemoryCommandJournalStorage phone;
  setUp(() => phone = MemoryCommandJournalStorage());

  /// Opens [page] as a fresh start of the app would: only the phone is kept.
  Future<void> open(
    WidgetTester tester,
    Widget page,
    List<Override> overrides,
  ) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [...overrides, ...keptDraftOverrides(phone)],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: catchNoticeOverlayBuilder,
          home: page,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpFeatureUi(tester);
  }

  Finder field(String key) => find.descendant(
    // The organizer page numbers its fields' keys each time it refills them.
    of: find.byWidgetPredicate(
      (widget) => switch (widget.key) {
        ValueKey<String>(:final value) =>
          value == key || value.startsWith('$key-'),
        _ => false,
      },
    ),
    matching: find.byType(EditableText),
  );
  String text(WidgetTester tester, String key) =>
      tester.widget<EditableText>(field(key)).controller.text;
  Future<void> type(WidgetTester tester, String key, String value) async {
    await tester.enterText(field(key), value);
    await tester.pump();
  }

  group('a message to an event', () {
    const message = 'host-compose-message';
    Future<void> compose(WidgetTester tester, {String? eventId}) => open(
      tester,
      HostComposeScreen(
        organizerId: peopleOrganizer.id,
        eventId: eventId,
        now: peopleNow,
      ),
      [
        ...hostPeopleCaptureOverrides(),
        hostComposeCommandsProvider.overrideWithValue(_Compose()),
      ],
    );

    testWidgets('comes back until it is sent', (tester) async {
      await compose(tester);
      await type(tester, message, 'Doors open at seven.');
      await close(tester);

      await compose(tester);
      expect(text(tester, message), 'Doors open at seven.');
      await tester.tap(find.text('Send to 79'));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('host-compose-review-send')));
      await pumpFeatureUi(tester);
      await close(tester);

      await compose(tester);
      expect(text(tester, message), isEmpty);
      await close(tester);
    });

    testWidgets('is not shown for another event', (tester) async {
      await compose(tester);
      await type(tester, message, 'Doors open at seven.');
      await close(tester);
      await compose(tester, eventId: 'another-event');
      expect(find.text('Doors open at seven.'), findsNothing);
      await close(tester);
    });
  });

  group('the organizer page', () {
    Future<void> edit(WidgetTester tester, Organizer organizer) => open(
      tester,
      OrganizerPageEditScreen(initialOrganizerId: organizer.id),
      [
        hostOrganizerScopeProvider(
          organizerId: organizer.id,
        ).overrideWithValue((
          scope: HostOrganizerScope(
            uid: organizerOwnerUid,
            organizer: organizer,
            organizers: [organizer],
          ),
          gap: null,
          error: null,
        )),
        hostOrganizerEditControllerProvider.overrideWithValue(_Edit()),
      ],
    );
    final area = 'page-edit-${PageEditField.area.name}';

    testWidgets('keeps what was typed over the page as it is now', (
      tester,
    ) async {
      final organizer = lanternLane();
      await edit(tester, organizer);
      await type(tester, area, 'Khar West');
      await close(tester);

      // Someone on the team renamed it meanwhile.
      await edit(tester, organizer.copyWith(name: 'Lantern Lane Club'));
      expect(text(tester, area), 'Khar West');
      expect(find.text('Lantern Lane Club'), findsWidgets);
      expect(find.textContaining('not saved yet'), findsOneWidget);

      await tester.tap(find.text('Discard'));
      await pumpFeatureUi(tester);
      expect(text(tester, area), 'Bandra West');
      await close(tester);
      await edit(tester, organizer);
      expect(text(tester, area), 'Bandra West');
      await close(tester);
    });
  });
}

class _Compose implements HostComposeCommands {
  @override
  String newRequestId() => 'request';

  @override
  Future<EventUpdateReview> review({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
  }) async => _answer(EventUpdateStatus.ready);

  @override
  Future<EventUpdateReview> sendReviewed({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
    required EventUpdateReview review,
  }) async => _answer(EventUpdateStatus.sent);

  EventUpdateReview _answer(EventUpdateStatus status) => EventUpdateReview(
    status: status,
    previewHash: 'hash',
    headline: 'Update to 74 guests',
    lines: const ['Text'],
    recipientCount: 74,
    partial: false,
  );

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Edit extends Fake implements HostOrganizerEditController {}
