import 'package:catch_dating_app/contexts/connections/domain/match.dart';
import 'package:catch_dating_app/contexts/safety/data/safety_repository.dart';
import 'package:catch_dating_app/pages/chat/widgets/chat_input.dart';
import 'package:catch_dating_app/pages/reviews/review_keys.dart';
import 'package:catch_dating_app/safety/presentation/settings_keys.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart' show Scrollable, TextField, ValueKey;
import 'package:flutter_test/flutter_test.dart';

import '../apps/consumer/integration_test/support/consumer_app_shell.dart';

void main() {
  ensureAppShellTestBinding();

  testWidgets('matches list opens chat and resets unread state', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final match = Match(
      id: 'match-1',
      user1Id: user.uid,
      user2Id: 'runner-2',
      eventIds: const ['run-1'],
      createdAt: DateTime(2026, 4, 23, 9),
      lastMessageAt: DateTime(2026, 4, 23, 10),
      lastMessagePreview: 'See you at the event',
      lastMessageSenderId: 'runner-2',
      unreadCounts: const {'runner-1': 1},
    );
    final profile = event_helpers.buildPublicProfile(
      uid: 'runner-2',
      name: 'Taylor',
    );
    final conversationRepository = FakeShellConversationRepository();
    final safetyRepository = FakeShellSafetyRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        matches: [match],
        publicProfiles: [profile],
        conversationRepository: conversationRepository,
        safetyRepository: safetyRepository,
      ),
    );

    await openAppTab(tester, 'Chats');
    // People you met and event groups share one page.
    expect(find.text('Your event conversations'), findsOneWidget);
    expect(find.text('Taylor'), findsOneWidget);
    expect(find.text('See you at the event'), findsOneWidget);

    await tester.tap(find.text('Taylor'));
    await pumpAppShellFrames(tester);

    expect(find.text('Say hi to Taylor!'), findsOneWidget);
    expect(
      conversationRepository.markReadCalls,
      contains(('match-1', user.uid)),
    );

    await tester.enterText(
      find.descendant(
        of: find.byKey(ChatInput.fieldLaneKey),
        matching: find.byType(TextField),
      ),
      '  See you there  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(ChatInput.sendButtonKey));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(
      conversationRepository.sentTextMessages,
      contains(
        SentTextMessage(
          conversationId: match.id,
          senderId: user.uid,
          text: 'See you there',
        ),
      ),
    );

    await tester.tap(find.byTooltip('Chat actions'));
    await pumpAppShellFrames(tester);
    await tester.tap(find.text('Report'));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(safetyRepository.reportedUserId, profile.uid);
    expect(safetyRepository.reportContextId, match.id);
    expect(find.text('Report submitted for Taylor.'), findsOneWidget);

    // The notice temporarily covers the top-bar action; close it before
    // opening the next menu, just as a person would in the app.
    await tester.tap(find.byTooltip('Dismiss'));
    await pumpAppShellFrames(tester);
    expect(find.text('Report submitted for Taylor.'), findsNothing);

    await tester.tap(find.byTooltip('Chat actions'));
    await pumpAppShellFrames(tester);
    await tester.tap(find.text('Block'));
    await pumpAppShellFrames(tester);
    await tester.tap(find.widgetWithText(CatchButton, 'Block'));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(safetyRepository.blockedUserId, profile.uid);
  });

  testWidgets('settings opens payment history from profile', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(uid: user.uid, user: user),
    );

    await openAppTab(tester, 'You');
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppShellFrames(tester);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.byKey(SettingsKeys.paymentHistoryRow), findsOneWidget);

    await tester.ensureVisible(find.byKey(SettingsKeys.paymentHistoryRow));
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.paymentHistoryRow));
    await pumpAppShellFrames(tester);
    expect(find.text('Payments and refunds'), findsOneWidget);
    expect(find.text('No payments yet'), findsOneWidget);
  });

  testWidgets('settings opens review history from profile', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(uid: user.uid, user: user),
    );

    await openAppTab(tester, 'You');
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppShellFrames(tester);

    await tester.ensureVisible(find.byKey(SettingsKeys.reviewHistoryRow));
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.reviewHistoryRow));
    await pumpAppShellFrames(tester);
    expect(find.text('Review history'), findsOneWidget);
    expect(find.text('No reviews yet'), findsOneWidget);
  });

  testWidgets('attended event detail submits a review', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final run = event_helpers.buildEvent(
      id: 'review-run-1',
      organizerId: organizer.id,
      startTime: DateTime.now().subtract(const Duration(hours: 2)),
      endTime: DateTime.now().subtract(const Duration(hours: 1)),
      meetingPoint: 'Carter Road Amphitheatre',
      bookedCount: 1,
    );
    final reviewsRepository = FakeShellReviewsRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        organizerEvents: {
          organizer.id: [run],
        },
        attendedEvents: [run],
        reviewsRepository: reviewsRepository,
      ),
    );

    // A club schedule lists only upcoming events, so no screen this suite
    // mounts links to a past one; the journey under test starts on its page.
    await openEventDetailDirect(tester, organizer: organizer, event: run);
    // The page scrolls; the booking dock's bounded text scrolls on its own.
    await tester.scrollUntilVisible(
      find.byKey(ReviewKeys.writeReviewButton),
      300,
      // The page's own scroll view; the strips inside it scroll sideways.
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('event_detail.scroll_view')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(ReviewKeys.writeReviewButton));
    await pumpAppShellFrames(tester);

    await tester.tap(find.byKey(ReviewKeys.ratingStar(4)));
    await tester.enterText(find.byType(TextField), '  Friendly crew.  ');
    await tester.tap(find.byKey(ReviewKeys.submitReviewButton));
    await flushAppShellCallbacks(tester);
    await pumpMutationUi(tester);

    expect(reviewsRepository.addedReview?.organizerId, organizer.id);
    expect(reviewsRepository.addedReview?.eventId, run.id);
    expect(reviewsRepository.addedReview?.reviewerUserId, user.uid);
    expect(reviewsRepository.addedReview?.reviewerName, user.name);
    expect(reviewsRepository.addedReview?.rating, 4);
    expect(reviewsRepository.addedReview?.comment, 'Friendly crew.');
  });

  testWidgets('review history edits and deletes an existing review', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final run = event_helpers.buildEvent(
      id: 'review-run-1',
      meetingPoint: 'Carter Road Amphitheatre',
    );
    final review = event_helpers.buildReview(
      id: '${run.id}~${user.uid}',
      organizerId: run.organizerId,
      eventId: run.id,
      reviewerUserId: user.uid,
      reviewerName: user.name,
      rating: 3,
      comment: 'Good route.',
    );
    final reviewsRepository = FakeShellReviewsRepository(
      reviewsByUser: [review],
    );

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        signedUpEvents: [run],
        reviewsByUser: [review],
        reviewsRepository: reviewsRepository,
      ),
    );

    await openAppTab(tester, 'You');
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppShellFrames(tester);
    await tester.ensureVisible(find.byKey(SettingsKeys.reviewHistoryRow));
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.reviewHistoryRow));
    await pumpAppShellFrames(tester);

    expect(find.text('Good route.'), findsOneWidget);

    await tester.tap(find.byKey(ReviewKeys.editReviewButton(review.id)));
    await pumpAppShellFrames(tester);
    await tester.enterText(find.byType(TextField), '  Even better now.  ');
    await tester.tap(find.byKey(ReviewKeys.ratingStar(5)));
    await tester.tap(find.byKey(ReviewKeys.submitReviewButton));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(reviewsRepository.updatedReview?.id, review.id);
    expect(reviewsRepository.updatedReview?.rating, 5);
    expect(reviewsRepository.updatedReview?.comment, 'Even better now.');

    await tester.tap(find.byKey(ReviewKeys.editReviewButton(review.id)));
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(ReviewKeys.deleteReviewButton));
    await pumpAppShellFrames(tester);
    await tester.tap(find.widgetWithText(CatchButton, 'Delete'));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(reviewsRepository.deletedReviewId, review.id);
  });

  testWidgets('settings signs out through auth controller', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final authRepository = FakeShellAuthRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        authRepository: authRepository,
      ),
    );

    await openAppTab(tester, 'You');
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppShellFrames(tester);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.byKey(SettingsKeys.signOutRow), findsOneWidget);
    await tester.ensureVisible(find.byKey(SettingsKeys.signOutRow));
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(SettingsKeys.signOutRow));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(authRepository.signOutCallCount, 1);
  });

  testWidgets(
    'settings updates notification preferences and unblocks account',
    (tester) async {
      final user = buildSocialReadyUser(
        name: 'Suvrat Garg',
      ).copyWith(prefsWeeklyDigest: false);
      final userProfileRepository = FakeShellUserProfileRepository();
      final safetyRepository = FakeShellSafetyRepository(
        blockedUsers: [
          BlockedUser(
            uid: 'blocked-1',
            source: 'chat',
            createdAt: DateTime(2026, 5),
          ),
        ],
      );
      final blockedProfile = event_helpers.buildPublicProfile(
        uid: 'blocked-1',
        name: 'Riya',
      );

      await pumpCatchAppShell(
        tester,
        overrides: appShellTestOverrides(
          uid: user.uid,
          user: user,
          userProfileRepository: userProfileRepository,
          safetyRepository: safetyRepository,
          publicProfiles: [blockedProfile],
        ),
      );

      await openAppTab(tester, 'You');
      await tester.tap(find.byTooltip('Settings'));
      await pumpAppShellFrames(tester);
      await tester.scrollUntilVisible(
        find.byKey(SettingsKeys.weeklyDigestSwitch),
        240,
      );
      await pumpAppShellFrames(tester);
      await tester.tap(find.byKey(SettingsKeys.weeklyDigestSwitch));
      await flushAppShellCallbacks(tester);
      await pumpAppShellFrames(tester);

      expect(userProfileRepository.updatedUid, user.uid);
      expect(userProfileRepository.updatedFields, {'prefsWeeklyDigest': true});

      await tester.scrollUntilVisible(find.text('Riya'), 240);
      await pumpAppShellFrames(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(SettingsKeys.unblockButton('blocked-1')),
          matching: find.text('Unblock'),
        ),
      );
      await flushAppShellCallbacks(tester);
      await pumpAppShellFrames(tester);

      expect(safetyRepository.unblockedUserId, 'blocked-1');
      expect(find.text('Account unblocked.'), findsOneWidget);
    },
  );

  testWidgets('settings requests account deletion after confirmation', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final safetyRepository = FakeShellSafetyRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        safetyRepository: safetyRepository,
      ),
    );

    await openAppTab(tester, 'You');
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppShellFrames(tester);
    await tester.scrollUntilVisible(
      find.byKey(SettingsKeys.deleteAccountRow),
      320,
    );
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(SettingsKeys.deleteAccountRow));
    await pumpAppShellFrames(tester);

    expect(find.text('Delete account?'), findsOneWidget);

    await tester.tap(find.widgetWithText(CatchButton, 'Delete'));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(safetyRepository.requestDeletionCallCount, 1);
  });
}
