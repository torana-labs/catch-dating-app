import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_pages/event/event_share_card.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  testWidgets('exports an event invite as a png with the event link', (
    tester,
  ) async {
    ShareParams? sharedParams;
    final event = buildEvent(
      meetingPoint: 'Bandra',
      startTime: DateTime(2026, 6, 1, 18),
      endTime: DateTime(2026, 6, 1, 20),
      bookedCount: 12,
    );
    final share = ExternalShareController((params) async {
      sharedParams = params;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showEventShareCardSheet(
                  context,
                  event: event,
                  share: share,
                  inviteCode: 'VIP42',
                  inviteLinkId: 'invite-link-1',
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);

    expect(find.byKey(CatchShareCardSheet.cardPreviewKey), findsOneWidget);
    expect(find.byType(EventShareCard), findsOneWidget);
    expect(find.text('OUTMORE INVITE'), findsOneWidget);
    expect(find.text(event.title), findsOneWidget);
    expect(find.text('Bandra'), findsOneWidget);

    await tester.tap(find.byKey(CatchShareCardSheet.shareButtonKey));
    await tester.pump();
    await pumpFeatureUi(tester);
    await tester.runAsync(() async {
      for (var i = 0; i < 20 && sharedParams == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });

    expect(sharedParams?.subject, 'Join me at ${event.title}');
    expect(sharedParams?.text, contains('invite=VIP42'));
    expect(sharedParams?.text, contains('il=invite-link-1'));
    expect(sharedParams?.files, hasLength(1));
    expect(sharedParams?.fileNameOverrides, ['outmore-event-invite.png']);
  });

  testWidgets('uses a personal invite URL and records only share intent', (
    tester,
  ) async {
    ShareParams? sharedParams;
    var shareIntentCount = 0;
    final event = buildEvent();
    final share = ExternalShareController((params) async {
      sharedParams = params;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showEventShareCardSheet(
                context,
                event: event,
                share: share,
                inviteUri: Uri.parse(
                  '${Brand.webOrigin}/invite/v2_personal_token',
                ),
                onShareIntent: () async => shareIntentCount += 1,
              ),
              child: const Text('Open personal share'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open personal share'));
    await pumpFeatureUi(tester);
    expect(shareIntentCount, 0);

    await tester.tap(find.byKey(CatchShareCardSheet.shareButtonKey));
    await tester.pump();
    await pumpFeatureUi(tester);
    await tester.runAsync(() async {
      for (var i = 0; i < 20 && sharedParams == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });

    expect(shareIntentCount, 1);
    expect(
      sharedParams?.text,
      contains('${Brand.webOrigin}/invite/v2_personal_token'),
    );
  });

  testWidgets('a price the host still hides is never shared as free', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: EventShareCard(
            // The guest-safe copy of the event leaves the amount out.
            event: buildEvent().copyWith(priceHiddenUntilBookingOpens: true),
          ),
        ),
      ),
    );

    expect(find.text('Price when booking opens'), findsOneWidget);
    expect(find.text('Free'), findsNothing);
  });
}
