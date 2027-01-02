import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_pages/chat/widgets/event_chat_message_tile.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_chat_message_actions_controller_test.dart' show messagePage;
import 'event_chat_participants_widget_test.dart' show RoomFixtureController;

class SafetyFixture extends RoomFixtureController {
  SafetyFixture({this.manage = true, this.goesFirst = false});

  /// A host (true) or a member of the room.
  final bool manage;
  final calls = <(EventChatSafetyAction, EventChatReportReason?, String)>[];
  @override
  Future<EventChatState> build(String eventId) async {
    final base = await super.build(eventId);
    final access = base.access;
    return EventChatState(
      uid: 'maya',
      access: manage
          ? access
          : EventChatAccess(
              eventId: access.eventId,
              title: access.title,
              organizerId: access.organizerId,
              roomStatus: access.roomStatus,
              roomRevision: access.roomRevision,
              membershipStatus: access.membershipStatus,
              membershipRevision: access.membershipRevision,
              canManage: false,
              canJoin: access.canJoin,
              canReadMessages: access.canReadMessages,
              profileClaimRequired: access.profileClaimRequired,
              termsVersion: access.termsVersion,
            ),
      messages: messagePage().messages,
      typing: const [],
      nextBeforeSequence: null,
      receivedAt: base.receivedAt,
      serverTimeMillis: 0,
    );
  }

  /// The sender takes the message back while the reason is chosen.
  final bool goesFirst;
  final foreground = <bool>[];
  @override
  void setForeground(bool value) => foreground.add(value);

  @override
  Future<bool> actOnMessage(
    EventChatMessage message,
    EventChatSafetyAction action, {
    required String reviewedUid,
    EventChatReportReason? reason,
  }) async {
    calls.add((action, reason, reviewedUid));
    if (!goesFirst) return true;
    final current = state.requireValue;
    state = AsyncData(
      EventChatState(
        uid: current.uid,
        access: current.access,
        messages: const [],
        typing: const [],
        nextBeforeSequence: null,
        receivedAt: current.receivedAt,
        serverTimeMillis: 0,
      ),
    );
    return false;
  }
}

const captureKey = ValueKey('safety-capture');
Future<void> capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['CATCH_CHAT_SAFETY_CAPTURE_DIR'];
  if (directory == null) return;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(captureKey))
        .toImage();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File(
        '$directory/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<SafetyFixture> pumpSafety(
  WidgetTester tester, {
  bool dark = false,
  double scale = 1,
  bool manage = true,
  bool goesFirst = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final fixture = SafetyFixture(manage: manage, goesFirst: goesFirst);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((_) => Stream.value('maya')),
        eventChatControllerProvider('event').overrideWith(() => fixture),
      ],
      child: RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark : AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: CatchNoticeOverlay(child: child!),
          ),
          home: const EventChatScreen(eventId: 'event'),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return fixture;
}

void main() {
  setUpAll(loadCatchTestFonts);
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('report reason is explicit and readable $dark $scale', (
        tester,
      ) async {
        final fixture = await pumpSafety(tester, dark: dark, scale: scale);
        await tester.tap(findByTooltip('Message actions'));
        await pumpFeatureUi(tester);
        expect(find.text('Report message'), findsOneWidget);
        expect(find.text('Remove message'), findsOneWidget);
        // Block is a safety action, so a host keeps it beside Remove.
        expect(find.text('Block this person'), findsOneWidget);
        await capture(tester, 'menu-${dark ? 'dark' : 'light'}-$scale');
        final report = find.text('Report message');
        await tester.ensureVisible(report);
        await tester.tap(report);
        await pumpFeatureUi(tester);
        expect(fixture.calls, isEmpty);
        expect(
          find.textContaining('Whoever sent it won’t see your report'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await capture(tester, 'report-${dark ? 'dark' : 'light'}-$scale');
        final spam = find.text('Spam or scam');
        await tester.ensureVisible(spam);
        await tester.tap(spam);
        await pumpFeatureUi(tester);
        expect(fixture.calls, [
          (EventChatSafetyAction.report, EventChatReportReason.spam, 'maya'),
        ]);
        expect(find.text('Report sent to ${Brand.name}.'), findsOneWidget);
        // In the background the chat is not there to report from.
        expect(fixture.foreground, [true]);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  testWidgets('a report that came too late says so', (tester) async {
    final fixture = await pumpSafety(tester, goesFirst: true);
    await tester.tap(findByTooltip('Message actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Report message'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Spam or scam'));
    await pumpFeatureUi(tester);
    expect(fixture.calls, hasLength(1));
    expect(find.textContaining('your report wasn’t sent'), findsOneWidget);
    expect(find.textContaining('Report sent'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('one menu beside a message holds everything it offers', (
    tester,
  ) async {
    await pumpSafety(tester);
    expect(findByTooltip('React'), findsNothing);
    await tester.tap(findByTooltip('Message actions'));
    await pumpFeatureUi(tester);
    for (final label in [
      'React',
      'Reply',
      'View event profile',
      'Report message',
      'Block this person',
      'Remove message',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text('React'));
    await pumpFeatureUi(tester);
    expect(find.byType(EventChatReactionSection), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a member can block; cancelling writes nothing', (tester) async {
    final fixture = await pumpSafety(tester, manage: false);
    await tester.tap(findByTooltip('Message actions'));
    await pumpFeatureUi(tester);
    expect(find.text('Remove message'), findsNothing);
    await tester.tap(find.text('Block this person'));
    await pumpFeatureUi(tester);
    expect(find.textContaining('They stay in the event'), findsOneWidget);
    expect(fixture.calls, isEmpty);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(fixture.calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a host removes a message only after confirming', (tester) async {
    final fixture = await pumpSafety(tester);
    await tester.tap(findByTooltip('Message actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Remove message'));
    await pumpFeatureUi(tester);
    expect(
      find.textContaining('private record for safety review'),
      findsOneWidget,
    );
    expect(fixture.calls, isEmpty);
    await capture(tester, 'remove-confirmation');
    await tester.tap(find.widgetWithText(CatchButton, 'Remove message'));
    await pumpFeatureUi(tester);
    expect(fixture.calls, [(EventChatSafetyAction.remove, null, 'maya')]);
    expect(fixture.foreground, [true]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
