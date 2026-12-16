// Recording and fake repositories for the app-shell harness. Suites that
// assert on what the app wrote (sent messages, reviews, swipes, analytics)
// build these and pass them to appShellTestOverrides; the harness re-exports
// this file, so importing the harness is enough.
import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/swipe_candidate_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/swipe_repository.dart';
import 'package:catch_dating_app/contexts/connections/domain/swipe.dart';
import 'package:catch_dating_app/contexts/discovery/data/event_discovery_repository.dart';
import 'package:catch_dating_app/contexts/events/data/event_draft_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_draft.dart';
import 'package:catch_dating_app/contexts/messaging/data/conversation_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_draft_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer_draft.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/contexts/profiles/profiles.dart'
    show UpdateUserProfilePatch;
import 'package:catch_dating_app/contexts/reviews/data/reviews_repository.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/contexts/safety/data/safety_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_platform/firebase/push_installation_store.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart'
    as onboarding_helpers;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

class FakeShellEventDiscoveryRepository implements EventDiscoveryRepository {
  const FakeShellEventDiscoveryRepository(this.events);

  final List<Event> events;

  @override
  Future<List<Event>> fetchDiscoverableEvents(EventDiscoveryQuery query) async {
    return [
      for (final event in events)
        if (!event.startTime.isBefore(query.startAt) &&
            (query.endBefore == null ||
                event.startTime.isBefore(query.endBefore!)))
          event,
    ];
  }

  @override
  Future<CursorPage<Event, PageCursor<Event>>> fetchDiscoverableEventsPage(
    EventDiscoveryQuery query, {
    PageCursor<Event>? startAfter,
  }) async =>
      CursorPage(items: await fetchDiscoverableEvents(query), hasMore: false);

  @override
  Stream<List<Event>> watchSearchHitEvents(ExploreSearchEventsQuery query) =>
      Stream.value([
        for (final event in events)
          if (query.eventIds.contains(event.id)) event,
      ]);
}

class RecordingFcmService extends FcmService {
  RecordingFcmService()
    : super(
        PushInstallationStore(FakeFirebaseFirestore()),
        ErrorLogger.silent(),
      );

  final initializedUids = <String>[];

  @override
  bool get isSupportedPlatform => true;

  @override
  Future<void> initialize({
    required String uid,
    required GoRouter router,
    void Function(RemoteMessage message)? onForegroundMessage,
  }) async {
    initializedUids.add(uid);
  }

  @override
  Future<void> unregisterCurrentInstallation() async {}
}

class UnsupportedTestFcmService extends FcmService {
  UnsupportedTestFcmService()
    : super(
        PushInstallationStore(FakeFirebaseFirestore()),
        ErrorLogger.silent(),
      );

  @override
  bool get isSupportedPlatform => false;
}

class RecordingCrashReporter implements CrashReporter {
  final customKeys = <String, Object>{};
  final recordedErrors = <Object>[];
  bool? collectionEnabled;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    collectionEnabled = enabled;
  }

  @override
  Future<void> setCustomKey(String key, Object value) async {
    customKeys[key] = value;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    bool fatal = false,
    String? reason,
  }) async {
    recordedErrors.add(error);
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    bool fatal = false,
  }) async {
    recordedErrors.add(details.exception);
  }
}

class RecordingAnalyticsReporter implements AnalyticsReporter {
  final screenViews = <String>[];
  final events = <String>[];
  bool? collectionEnabled;
  String? userId;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    collectionEnabled = enabled;
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    events.add(name);
  }

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {
    screenViews.add(screenName);
  }

  @override
  Future<void> setUserId(String? userId) async {
    this.userId = userId;
  }
}

class NoopAnalyticsReporter implements AnalyticsReporter {
  const NoopAnalyticsReporter();

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {}

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

class FakeShellAuthRepository implements AuthRepository {
  FakeShellAuthRepository({String? uid, String? phoneNumber})
    : currentUserValue = uid == null
          ? null
          : onboarding_helpers.TestUser(uid: uid, phoneNumber: phoneNumber);

  final User? currentUserValue;
  int signOutCallCount = 0;

  @override
  User? get currentUser => currentUserValue;

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUserValue);

  @override
  Future<void> signOut() async {
    signOutCallCount += 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellUserProfileRepository implements UserProfileRepository {
  FakeShellUserProfileRepository({this.user});

  final UserProfile? user;
  String? updatedUid;
  Map<String, dynamic>? updatedFields;

  @override
  Future<UserProfile?> fetchUserProfile({required String? uid}) async {
    return user?.uid == uid ? user : null;
  }

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update profile',
  }) async {
    updatedUid = uid;
    updatedFields = Map<String, dynamic>.from(patch.toFieldsJson());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellReviewsRepository implements ReviewsRepository {
  FakeShellReviewsRepository({
    this.organizerReviews = const {},
    this.eventReviews = const {},
    this.reviewsByUser = const [],
  });

  final Map<String, List<Review>> organizerReviews;
  final Map<String, List<Review>> eventReviews;
  final List<Review> reviewsByUser;
  Review? addedReview;
  Review? updatedReview;
  String? deletedReviewId;

  @override
  Stream<List<Review>> watchReviewsForOrganizer(String organizerId) {
    return Stream.value(organizerReviews[organizerId] ?? const []);
  }

  @override
  Stream<List<Review>> watchReviewsForEvent(String eventId) {
    return Stream.value(eventReviews[eventId] ?? const []);
  }

  @override
  Stream<List<Review>> watchReviewsByUser(String reviewerUserId) {
    return Stream.value(reviewsByUser);
  }

  @override
  Stream<Review?> watchUserReviewForEvent({
    required String eventId,
    required String reviewerUserId,
  }) {
    for (final review in eventReviews[eventId] ?? const <Review>[]) {
      if (review.reviewerUserId == reviewerUserId) {
        return Stream.value(review);
      }
    }
    return Stream.value(null);
  }

  @override
  Future<void> addReview(Review review) async {
    addedReview = review;
  }

  @override
  Future<void> updateReview(Review review) async {
    updatedReview = review;
  }

  @override
  Future<void> deleteReview(String reviewId) async {
    deletedReviewId = reviewId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellPublicProfileRepository implements PublicProfileRepository {
  const FakeShellPublicProfileRepository(this.profiles);

  final List<PublicProfile> profiles;

  @override
  Future<List<PublicProfile>> fetchPublicProfiles(List<String> uids) async {
    final requested = uids.toSet();
    return profiles
        .where((profile) => requested.contains(profile.uid))
        .toList(growable: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellEventDraftRepository implements EventDraftRepository {
  @override
  Future<List<EventDraft>> loadDrafts({
    required String organizerId,
    required String userId,
  }) async {
    return const [];
  }

  @override
  Future<void> saveDraft({
    required String userId,
    required EventDraft draft,
  }) async {}

  @override
  Future<void> deleteDraft({
    required String organizerId,
    required String userId,
    required String draftId,
  }) async {}

  @override
  Future<void> deleteAllDrafts({
    required String organizerId,
    required String userId,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellOrganizerDraftRepository implements OrganizerDraftRepository {
  @override
  Future<OrganizerDraft?> loadDraft({required String userId}) async => null;

  @override
  Future<void> saveDraft({
    required String userId,
    required OrganizerDraft draft,
  }) async {}

  @override
  Future<void> deleteDraft({required String userId}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellConversationRepository implements ConversationRepository {
  final List<(String conversationId, String uid)> markReadCalls = [];
  final List<SentTextMessage> sentTextMessages = [];

  @override
  Future<ConversationMessagePage> fetchMessagesPage({
    required String conversationId,
    ConversationMessageCursor? cursor,
  }) async => const ConversationMessagePage(messages: []);

  @override
  Stream<List<ChatMessage>> watchMessages({required String conversationId}) =>
      Stream.value(const []);

  @override
  Future<String> createMessageId({required String conversationId}) async =>
      'message-1';

  @override
  Future<void> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String text,
    String? messageId,
  }) async {
    sentTextMessages.add(
      SentTextMessage(
        conversationId: conversationId,
        senderId: senderId,
        text: text,
      ),
    );
  }

  @override
  Future<void> sendImageMessage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String imageUrl,
  }) async {}

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
  }) async {
    markReadCalls.add((conversationId, uid));
  }
}

class FakeShellSwipeCandidateRepository implements SwipeCandidateRepository {
  const FakeShellSwipeCandidateRepository({this.candidates = const []});

  final List<PublicProfile> candidates;

  @override
  Future<List<PublicProfile>> fetchCandidates({required String eventId}) async {
    return candidates;
  }
}

class FakeShellSwipeRepository implements SwipeRepository {
  final List<Swipe> recordedSwipes = [];

  @override
  Future<void> recordSwipe({required Swipe swipe}) async {
    recordedSwipes.add(swipe);
  }

  @override
  Future<Set<String>> fetchSwipedUserIds({required String uid}) async {
    return recordedSwipes
        .where((swipe) => swipe.swiperId == uid)
        .map((swipe) => swipe.targetId)
        .toSet();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeShellSafetyRepository implements SafetyRepository {
  FakeShellSafetyRepository({this.blockedUsers = const []});

  final List<BlockedUser> blockedUsers;
  String? blockedUserId;
  String? blockSource;
  String? unblockedUserId;
  String? reportedUserId;
  String? reportSource;
  String? reportContextId;
  String? reportReasonCode;
  int requestDeletionCallCount = 0;

  @override
  Stream<List<BlockedUser>> watchBlockedUsers({required String uid}) {
    return Stream.value(blockedUsers);
  }

  @override
  Future<Set<String>> fetchBlockedUserIds({required String uid}) async {
    return const {};
  }

  @override
  Future<void> blockUser({
    required String targetUserId,
    String source = 'profile',
  }) async {
    blockedUserId = targetUserId;
    blockSource = source;
  }

  @override
  Future<void> unblockUser({required String targetUserId}) async {
    unblockedUserId = targetUserId;
  }

  @override
  Future<void> reportUser({
    required String targetUserId,
    String source = 'profile',
    String? reasonCode,
    String? contextId,
    String? notes,
  }) async {
    reportedUserId = targetUserId;
    reportSource = source;
    reportContextId = contextId;
    reportReasonCode = reasonCode;
  }

  @override
  Future<void> requestAccountDeletion() async {
    requestDeletionCallCount += 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SentTextMessage {
  const SentTextMessage({
    required this.conversationId,
    required this.senderId,
    required this.text,
  });

  final String conversationId;
  final String senderId;
  final String text;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SentTextMessage &&
          runtimeType == other.runtimeType &&
          conversationId == other.conversationId &&
          senderId == other.senderId &&
          text == other.text;

  @override
  int get hashCode => Object.hash(conversationId, senderId, text);
}
