import 'dart:async';

import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_organizers/domain/follower_update_allowance.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('submits trimmed follower copy and closes after acceptance', (
    tester,
  ) async {
    String? submitted;
    String? submittedRequestId;
    var requestSequence = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showHostFollowerUpdateSheet(
                    context: context,
                    remainingQuota: 2,
                    weeklyQuota: 3,
                    requestIdFactory: () => 'request-${requestSequence++}',
                    onSubmitPost: ({required requestId, required text}) async {
                      submittedRequestId = requestId;
                      submitted = text;
                      return null;
                    },
                  ),
                ),
                child: const Text('Open composer'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open composer'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-follower-update-text')),
        matching: find.byType(EditableText),
      ),
      '  Meet by the east gate.  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-follower-update-submit')));
    await pumpFeatureUi(tester);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1));

    expect(submitted, 'Meet by the east gate.');
    expect(submittedRequestId, 'request-0');
    expect(find.text('Post to followers'), findsNothing);
    expect(find.text('Posted to followers.'), findsOneWidget);
  });

  testWidgets('opens with what was typed last time and passes on the rest', (
    tester,
  ) async {
    final typed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HostFollowerUpdateSheet(
            remainingQuota: 2,
            weeklyQuota: 3,
            requestIdFactory: () => 'request',
            onSubmit: ({required requestId, required text}) async => null,
            text: 'Meet by the',
            onText: typed.add,
          ),
        ),
      ),
    );
    final field = find.descendant(
      of: find.byKey(const ValueKey('host-follower-update-text')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).controller.text, 'Meet by the');
    await tester.enterText(field, 'Meet by the east gate.');
    expect(typed, ['Meet by the east gate.']);
  });

  for (final (name, whatsapp, words) in [
    (
      'how many still fit on WhatsApp',
      const FollowerWhatsappAllowance(limit: 4, days: 30, left: 1),
      '1 of 4 left in 30 days',
    ),
    (
      'when the next one fits, and that this one is for the app only',
      FollowerWhatsappAllowance(
        limit: 4,
        days: 30,
        left: 0,
        nextAt: DateTime(2027, 2, 3, 18, 30),
      ),
      'Again from 3 Feb, 6:30 PM',
    ),
    ('nothing about WhatsApp while nobody knows', null, null),
  ]) {
    testWidgets('says before sending $name', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: HostFollowerUpdateSheet(
              remainingQuota: 2,
              weeklyQuota: 3,
              whatsapp: whatsapp,
              requestIdFactory: () => 'request',
              onSubmit: ({required requestId, required text}) async => null,
              text: 'Meet by the east gate.',
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('host-follower-update-whatsapp')),
        words == null ? findsNothing : findsOneWidget,
      );
      if (words != null) expect(find.text(words), findsOneWidget);
      expect(find.text('2 of 3 left this week'), findsOneWidget);
      expect(
        find.textContaining('This one goes out in the app only.'),
        whatsapp?.left == 0 ? findsOneWidget : findsNothing,
      );
      expect(
        tester
            .widget<CatchButton>(
              find.byKey(const ValueKey('host-follower-update-submit')),
            )
            .onPressed,
        isNotNull,
        reason: 'past the limit it still goes out in the app',
      );
    });
  }

  test('an earlier count is not shown as current', () {
    const earlier = FollowerUpdateAllowance(
      whatsapp: FollowerWhatsappAllowance(limit: 4, days: 30, left: 1),
    );
    for (final (read, status) in [
      (const CatchAsyncState.data(earlier), HostSendsReadStatus.ready),
      (const CatchAsyncState.refreshing(earlier), HostSendsReadStatus.loading),
      (
        CatchAsyncState.staleData(earlier, StateError('offline')),
        HostSendsReadStatus.error,
      ),
    ]) {
      expect(hostFollowerAllowanceStatus(read), status);
    }
  });

  testWidgets('a late answer about WhatsApp still shows before posting', (
    tester,
  ) async {
    final answer = ValueNotifier<FollowerWhatsappAllowance?>(null);
    addTearDown(answer.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showHostFollowerUpdateSheet(
                    context: context,
                    remainingQuota: 2,
                    weeklyQuota: 3,
                    watchAllowance: (sheet) => ValueListenableBuilder(
                      valueListenable: answer,
                      builder: (_, value, _) => sheet(
                        value,
                        value == null
                            ? HostSendsReadStatus.loading
                            : HostSendsReadStatus.ready,
                      ),
                    ),
                    requestIdFactory: () => 'request',
                    onSubmitPost: ({required requestId, required text}) async =>
                        null,
                  ),
                ),
                child: const Text('Open composer'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open composer'));
    await pumpFeatureUi(tester);
    expect(find.text('Checking availability…'), findsOneWidget);
    answer.value = FollowerWhatsappAllowance(
      limit: 4,
      days: 30,
      left: 0,
      nextAt: DateTime(2027, 2, 3, 9),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Checking availability…'), findsNothing);
    expect(find.text('Again from 3 Feb, 9:00 AM'), findsOneWidget);
    expect(
      find.textContaining('This one goes out in the app only.'),
      findsOneWidget,
    );
  });

  testWidgets('retry reuses the request id until the copy changes', (
    tester,
  ) async {
    final requestIds = <String>[];
    var requestSequence = 0;
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showHostFollowerUpdateSheet(
                    context: context,
                    remainingQuota: 2,
                    weeklyQuota: 3,
                    requestIdFactory: () => 'request-${requestSequence++}',
                    onSubmitPost: ({required requestId, required text}) async {
                      requestIds.add(requestId);
                      attempts += 1;
                      if (attempts == 1) {
                        throw StateError('temporary failure');
                      }
                      return null;
                    },
                  ),
                ),
                child: const Text('Open composer'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open composer'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-follower-update-text')),
        matching: find.byType(EditableText),
      ),
      'Meet by the east gate.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-follower-update-submit')));
    await pumpFeatureUi(tester);
    expect(find.text('This update wasn’t posted. Try again.'), findsOneWidget);

    // The error line grows the sheet, so bring the button back into view.
    await tester.ensureVisible(
      find.byKey(const ValueKey('host-follower-update-submit')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('host-follower-update-submit')));
    await pumpFeatureUi(tester);

    expect(requestIds, ['request-0', 'request-0']);
    expect(find.text('Posted to followers.'), findsOneWidget);
  });

  testWidgets('says where the update goes, and offers no channel to pick', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showHostFollowerUpdateSheet(
                    context: context,
                    remainingQuota: 2,
                    weeklyQuota: 3,
                    requestIdFactory: () => 'request-1',
                    // The server chose WhatsApp for four followers.
                    onSubmitPost: ({required requestId, required text}) async =>
                        4,
                  ),
                ),
                child: const Text('Open composer'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open composer'));
    await pumpFeatureUi(tester);
    expect(
      find.textContaining('on Home and under Notifications'),
      findsOneWidget,
    );
    expect(find.byType(CatchToggleInput), findsNothing);
    expect(find.textContaining('WhatsApp'), findsNothing);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-follower-update-text')),
        matching: find.byType(EditableText),
      ),
      'New Sunday run.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-follower-update-submit')));
    await pumpFeatureUi(tester);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1));
    expect(
      find.text('Posted to followers. Sending on WhatsApp to 4 followers.'),
      findsOneWidget,
    );
  });
}
