import 'dart:async';

import 'package:catch_events/data/event_callable_responses.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

// The compose screen shows what a message says and who gets it, then sends
// exactly that. Both go under one request id per draft, so a retry after a
// failure cannot send it twice.

/// Records each review and send, and fails the sends listed in
/// [failAttempts].
class _FakeComposeCommands implements HostComposeCommands {
  _FakeComposeCommands({
    this.failAttempts = const {},
    this.reviewStatus = EventUpdateStatus.ready,
    this.partial = false,
  });

  final Set<int> failAttempts;
  final EventUpdateStatus reviewStatus;

  /// Whether some phones got no alert.
  final bool partial;

  /// Holds the next review until the test lets it go.
  Completer<void>? gate;
  final reviewedIds = <String>[];
  final sentIds = <String>[];
  final sentHashes = <String>[];
  int generatedIds = 0;

  @override
  String newRequestId() => 'request-${++generatedIds}';

  @override
  Future<EventUpdateReview> review({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
  }) async {
    reviewedIds.add(requestId);
    if (gate case final gate?) await gate.future;
    return _review(reviewStatus, 'Text: $body');
  }

  @override
  Future<EventUpdateReview> sendReviewed({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
    required EventUpdateReview review,
  }) async {
    sentIds.add(requestId);
    sentHashes.add(review.previewHash);
    if (failAttempts.contains(sentIds.length)) {
      throw StateError('temporary failure');
    }
    return _review(EventUpdateStatus.sent, 'Sent');
  }

  EventUpdateReview _review(EventUpdateStatus status, String line) =>
      EventUpdateReview(
        status: status,
        previewHash: 'hash-${reviewedIds.length}',
        headline: status == EventUpdateStatus.refused
            ? "We can't send this update."
            : 'Update to 74 guests',
        lines: [line],
        // Five booked guests can't get it in the app.
        recipientCount: 74,
        partial: partial && status == EventUpdateStatus.sent,
      );

  @override
  Future<SendEventBroadcastCallableResponse> send({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
  }) => throw UnimplementedError('Nothing goes out unread from here.');
}

Future<void> _pump(WidgetTester tester, _FakeComposeCommands commands) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostPeopleCaptureOverrides(),
        hostComposeCommandsProvider.overrideWithValue(commands),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostComposeScreen(
          organizerId: peopleOrganizer.id,
          now: peopleNow,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey<String>('host-compose-message')),
      matching: find.byType(EditableText),
    ),
    text,
  );
  await pumpFeatureUi(tester);
}

Future<void> _review(WidgetTester tester) async {
  await tester.tap(find.text('Send to 79'));
  await pumpFeatureUi(tester);
}

Future<void> _approve(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('host-compose-review-send')));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('nothing goes out until the host has read it', (tester) async {
    final commands = _FakeComposeCommands();
    await _pump(tester, commands);
    await _write(tester, 'Doors open at seven.');

    await _review(tester);
    expect(find.text('Text: Doors open at seven.'), findsOneWidget);
    expect(find.text('Send to 74'), findsOneWidget);
    expect(commands.sentIds, isEmpty);

    await _approve(tester);
    expect(commands.sentIds, ['request-1']);
    expect(commands.sentHashes, ['hash-1']);
  });

  testWidgets('phones that got no alert are named until the host has read it', (
    tester,
  ) async {
    await _pump(tester, _FakeComposeCommands(partial: true));
    await _write(tester, 'Doors open at seven.');
    await _review(tester);
    await _approve(tester);

    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(find.text('Sent to 74 people'), findsOneWidget);
    expect(
      find.textContaining('Some phones didn’t get an alert.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    expect(find.text('Sent to 74 people'), findsNothing);
  });

  testWidgets('a message that cannot go says why and cannot be sent', (
    tester,
  ) async {
    final commands = _FakeComposeCommands(
      reviewStatus: EventUpdateStatus.refused,
    );
    await _pump(tester, commands);
    await _write(tester, 'Doors open at seven.');
    await _review(tester);

    expect(find.text("We can't send this update."), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-compose-review-send')),
      findsNothing,
    );
    expect(commands.sentIds, isEmpty);
  });

  testWidgets('a failed send is read again and retried under the same '
      'request id', (tester) async {
    final commands = _FakeComposeCommands(failAttempts: {1});
    await _pump(tester, commands);
    await _write(tester, 'Doors open at seven.');

    await _review(tester);
    await _approve(tester);
    expect(find.text('Send to 79'), findsOneWidget);
    // Why stays over the button until the next try.
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(find.byType(CatchNotice), findsOneWidget);

    await _review(tester);
    await _approve(tester);
    expect(commands.sentIds, ['request-1', 'request-1']);
    expect(commands.sentHashes, ['hash-1', 'hash-2']);
    expect(commands.generatedIds, 1);
  });

  testWidgets('changing the draft after a failure sends a new request id', (
    tester,
  ) async {
    final commands = _FakeComposeCommands(failAttempts: {1});
    await _pump(tester, commands);
    await _write(tester, 'Doors open at seven.');

    await _review(tester);
    await _approve(tester);
    await _write(tester, 'Doors open at eight.');
    await _review(tester);
    await _approve(tester);

    expect(commands.sentIds, ['request-1', 'request-2']);
  });

  testWidgets('while a message is on its way nothing else opens, and it goes '
      'once', (tester) async {
    final commands = _FakeComposeCommands()..gate = Completer<void>();
    await _pump(tester, commands);
    await _write(tester, 'Doors open at seven.');
    await tester.tap(find.text('Send to 79'));
    await tester.pump();
    for (final key in ['host-compose-audience', 'host-compose-ready-text']) {
      await tester.tapAt(tester.getCenter(find.byKey(ValueKey(key))));
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    }
    expect(find.byType(CatchSheet), findsNothing);
    expect(commands.reviewedIds, hasLength(1));
    commands.gate!.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Send to 74'), findsOneWidget);
  });

  testWidgets('the bar says who the message is from', (tester) async {
    await _pump(tester, _FakeComposeCommands());
    expect(find.textContaining('From ${peopleOrganizer.name} on'), findsOne);
  });

  testWidgets('a ready text goes after what is already written', (
    tester,
  ) async {
    await _pump(tester, _FakeComposeCommands());
    await _write(tester, 'Doors open at seven.');
    final row = find.text('Start from a ready text');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Change of plan'));
    await pumpFeatureUi(tester);
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(
      field.controller.text,
      startsWith('Doors open at seven.\nQuick update for'),
    );
  });
}
