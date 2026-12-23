import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_discovery/domain/saved_event.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_detail_view_model.freezed.dart';
part 'event_detail_view_model.g.dart';

@freezed
abstract class EventDetailViewModel with _$EventDetailViewModel {
  const factory EventDetailViewModel({
    /// What every reader sees: the record the website draws from. Null while a
    /// published [event] has none, which `eventPageWithoutRecord` covers.
    required EventPage? page,

    /// The event a guest books, shares and maps. Null while it is a draft,
    /// which only the organizer's team can open, as a preview.
    required Event? event,
    required UserProfile? userProfile,

    /// The reviews of this event the viewer may act on: their own to edit,
    /// and in the Host app the ones to answer.
    required List<Review> reviews,
    required bool isAuthenticated,
    required bool isHost,
    required bool isSaved,
    @Default(false) bool isOrganizerMember,
    required EventParticipation? participation,
  }) = _EventDetailViewModel;
}

// provider-graph: high-fan-out:eventDetailViewModelProvider accepted -- The nine dependencies form one Event Detail route projection: auth resolution, the page record, event and organizer authority, viewer profile, reviews, saved state, participation, and organizer membership. Their loading and error precedence is intentionally centralized so Event Detail and its map route cannot render inconsistent visibility or viewer actions.
/// **Pattern D: View-model provider**
///
/// Watches several stream/future providers and combines them into one
/// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
/// checked for loading/error so the combined result is [AsyncError] if any
/// input fails or [AsyncLoading] if any input is still loading.
///
/// **When to use this pattern:** Screens that need data from multiple
/// independent sources and want a single `.when(loading:error:data:)` call
/// instead of managing multiple async states.
///
/// A guest reads the published page record. The Host app opens the same screen
/// as a preview and reads the page as publishing now would build it, so a
/// draft shows there first; [draftOf] names its organizer, which a guest-safe
/// read of a draft event does not.
@riverpod
AsyncValue<EventDetailViewModel?> eventDetailViewModel(
  Ref ref,
  String eventId, {
  String? draftOf,
}) {
  final uidAsync = ref.watch(uidProvider);
  final uidState = catchAsyncStateFromAsyncValue(uidAsync);
  final uid = uidState.value;
  final isAuthenticated = uid != null;
  final eventAsync = ref.watch(watchEventProvider(eventId));
  final event = catchAsyncStateFromAsyncValue(eventAsync).value;
  final organizerId = event?.organizerId ?? draftOf;
  final organizerAsync = organizerId == null
      ? const AsyncData<Organizer?>(null)
      : ref.watch(fetchOrganizerProvider(organizerId));
  final ownsIt =
      uid != null &&
      catchAsyncStateFromAsyncValue(organizerAsync).value?.isHostedBy(uid) ==
          true;
  final AsyncValue<EventPage?> pageAsync = !AppConfig.appRole.isHost
      ? ref.watch(watchEventPageProvider(eventId))
      : ownsIt && organizerId != null
      ? ref.watch(
          eventPagePreviewProvider(organizerId: organizerId, eventId: eventId),
        )
      : const AsyncData(null);
  final savedEventAsync = uid == null
      ? const AsyncData<SavedEvent?>(null)
      : ref.watch(watchSavedEventProvider(uid, eventId));
  final participationAsync = uid == null
      ? const AsyncData<EventParticipation?>(null)
      : ref.watch(watchEventParticipationProvider(eventId, uid));
  final membershipAsync = uid == null || event == null
      ? const AsyncData<OrganizerFollow?>(null)
      : ref.watch(watchOrganizerFollowProvider(event.organizerId, uid));

  return buildEventDetailViewModel(
    pageAsync: pageAsync,
    eventAsync: eventAsync,
    userProfileAsync: ref.watch(watchUserProfileProvider),
    reviewsAsync: ref.watch(watchReviewsForEventProvider(eventId)),
    organizerAsync: organizerAsync,
    savedEventAsync: savedEventAsync,
    participationAsync: participationAsync,
    membershipAsync: membershipAsync,
    currentUid: uid,
    isAuthenticated: isAuthenticated,
    appRole: AppConfig.appRole,
    authResolved: uidState.hasData || uidState.hasError,
    authError: uidState.hasError ? uidState.error : null,
    authStackTrace: uidState.hasError ? uidState.stackTrace : null,
  );
}

AsyncValue<EventDetailViewModel?> buildEventDetailViewModel({
  required AsyncValue<EventPage?> pageAsync,
  required AsyncValue<Event?> eventAsync,
  required AsyncValue<UserProfile?> userProfileAsync,
  required AsyncValue<List<Review>> reviewsAsync,
  required AsyncValue<Organizer?> organizerAsync,
  required AsyncValue<SavedEvent?> savedEventAsync,
  required AsyncValue<EventParticipation?> participationAsync,
  AsyncValue<OrganizerFollow?> membershipAsync =
      const AsyncData<OrganizerFollow?>(null),
  required String? currentUid,
  required bool isAuthenticated,
  AppRole appRole = AppRole.consumer,
  bool authResolved = true,
  Object? authError,
  StackTrace? authStackTrace,
}) {
  final pageState = catchAsyncStateFromAsyncValue(pageAsync);
  final eventState = catchAsyncStateFromAsyncValue(eventAsync);
  final userProfileState = catchAsyncStateFromAsyncValue(userProfileAsync);
  final reviewsState = catchAsyncStateFromAsyncValue(reviewsAsync);
  final organizerState = catchAsyncStateFromAsyncValue(organizerAsync);
  final savedEventState = catchAsyncStateFromAsyncValue(savedEventAsync);
  final participationState = catchAsyncStateFromAsyncValue(participationAsync);
  final membershipState = catchAsyncStateFromAsyncValue(membershipAsync);

  // Do not transiently derive guest actions while Firebase auth is resolving.
  // This is especially important for route-extra fallbacks and save/review
  // controls whose policy differs for a signed-in viewer.
  if (!authResolved) return const AsyncLoading();

  if (authError != null) {
    return AsyncError(authError, authStackTrace ?? StackTrace.current);
  }

  // The page, the event and the organizer behind them are blocking for every
  // viewer: without all three the page shows the wrong guest actions.
  if (pageState.isLoading || eventState.isLoading || organizerState.isLoading) {
    return const AsyncLoading();
  }
  // For authenticated users, also block on reviews + user profile.
  if (isAuthenticated) {
    if (userProfileState.isLoading ||
        reviewsState.isLoading ||
        savedEventState.isLoading ||
        participationState.isLoading) {
      return const AsyncLoading();
    }
  }

  // Page and event errors are always fatal.
  if (pageState.hasError) {
    return AsyncError(
      pageState.error!,
      pageState.stackTrace ?? StackTrace.current,
    );
  }
  if (eventState.hasError) {
    return AsyncError(
      eventState.error!,
      eventState.stackTrace ?? StackTrace.current,
    );
  }
  if (organizerState.hasError) {
    return AsyncError(
      organizerState.error!,
      organizerState.stackTrace ?? StackTrace.current,
    );
  }

  // Reviews and userProfile errors only fatal for authenticated users.
  if (isAuthenticated) {
    if (userProfileState.hasError) {
      return AsyncError(
        userProfileState.error!,
        userProfileState.stackTrace ?? StackTrace.current,
      );
    }
    if (reviewsState.hasError) {
      return AsyncError(
        reviewsState.error!,
        reviewsState.stackTrace ?? StackTrace.current,
      );
    }
    if (savedEventState.hasError) {
      return AsyncError(
        savedEventState.error!,
        savedEventState.stackTrace ?? StackTrace.current,
      );
    }
    if (participationState.hasError) {
      return AsyncError(
        participationState.error!,
        participationState.stackTrace ?? StackTrace.current,
      );
    }
  }

  final page = pageState.value;
  final event = eventState.value;
  if (event == null && !appRole.isHost) return const AsyncData(null);
  final organizer = organizerState.value;
  if (organizer == null) return const AsyncData(null);
  final isOwnedHostRoute =
      isAuthenticated && currentUid != null && organizer.isHostedBy(currentUid);
  if (appRole.isHost && !isOwnedHostRoute) {
    return const AsyncData(null);
  }
  // The Host app previews the record itself. A guest can open an event whose
  // record is missing: anyone while its organizer is listed, and whoever holds
  // a place or a request whatever happened to the listing.
  if (page == null) {
    final standing = isAuthenticated ? participationState.value?.status : null;
    final holdsPlace =
        standing == EventParticipationStatus.signedUp ||
        standing == EventParticipationStatus.waitlisted ||
        standing == EventParticipationStatus.attended;
    if (appRole.isHost || !(organizer.isPubliclyBrowseable || holdsPlace)) {
      return const AsyncData(null);
    }
  }
  if (isAuthenticated && !isOwnedHostRoute && membershipState.isLoading) {
    return const AsyncLoading();
  }
  if (isAuthenticated && !isOwnedHostRoute && membershipState.hasError) {
    return AsyncError(
      membershipState.error!,
      membershipState.stackTrace ?? StackTrace.current,
    );
  }

  final userProfile = isAuthenticated ? userProfileState.value : null;
  final reviews = isAuthenticated
      ? (reviewsState.value ?? const <Review>[])
      : const <Review>[];
  final participation = isAuthenticated ? participationState.value : null;
  final isHost =
      isAuthenticated && currentUid != null && organizer.isHostedBy(currentUid);
  final isSaved = isAuthenticated && savedEventState.value != null;
  final isOrganizerMember =
      isAuthenticated &&
      membershipState.value?.status == OrganizerFollowStatus.active;

  return AsyncData(
    EventDetailViewModel(
      page: page,
      event: event,
      userProfile: userProfile,
      reviews: reviews,
      isAuthenticated: isAuthenticated,
      isHost: isHost,
      isSaved: isSaved,
      isOrganizerMember: isOrganizerMember,
      participation: participation,
    ),
  );
}
