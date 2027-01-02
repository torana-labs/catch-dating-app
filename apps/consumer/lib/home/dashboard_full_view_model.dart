import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/event_arrival_action.dart';
import 'package:catch_connections/domain/swipe_window.dart';
import 'package:catch_consumer_app/calendar/sample_event_card.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/explore_recommendations_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dashboard_full_view_model.g.dart';

const dashboardHomeClockTick = swipeWindowClockTick;

/// How many days Home's week reaches, today included.
const dashboardHomeWeekDays = 7;

/// The most events the "near you" rail and the followed organisers' list
/// show; Explore has the rest.
const dashboardHomeNearYouLimit = 6;
const dashboardHomeFollowingLimit = 3;

/// The time for the pages that sort a guest's events by it: Home, You, Your
/// plans and Saved. It moves on while they are open, so a day that passes and
/// an event that ends are not left standing.
@riverpod
DateTime dashboardNow(Ref ref) {
  final clock = ref.watch(appClockProvider);
  final tick = clock.timer(dashboardHomeClockTick, ref.invalidateSelf);
  ref.onDispose(tick.cancel);
  return clock.now();
}

enum DashboardSectionStatus { loading, error, data }

/// One of Home's independent reads: the screen shows while a section loads
/// or fails, and the section says so on its own.
class DashboardSectionModel<T> {
  const DashboardSectionModel._({required this.status, this.data, this.error});

  const DashboardSectionModel.loading()
    : this._(status: DashboardSectionStatus.loading);

  const DashboardSectionModel.error(Object error)
    : this._(status: DashboardSectionStatus.error, error: error);

  const DashboardSectionModel.data(T data)
    : this._(status: DashboardSectionStatus.data, data: data);

  factory DashboardSectionModel.from(AsyncValue<T> value) {
    final state = catchAsyncStateFromAsyncValue(value);
    if (state.hasError) return DashboardSectionModel.error(state.error!);
    if (state.isLoading) return const DashboardSectionModel.loading();
    return DashboardSectionModel.data(state.value as T);
  }

  final DashboardSectionStatus status;
  final T? data;

  /// The original error, so the UI maps it to copy and a retry.
  final Object? error;

  bool get isLoading => status == DashboardSectionStatus.loading;
  bool get hasError => status == DashboardSectionStatus.error;
}

/// Home's time axis: what is next for the guest, the rest of their week,
/// what is on near them and what the organisers they follow have coming.
class DashboardFullViewModel {
  const DashboardFullViewModel({
    required this.upcomingEvents,
    required this.nextEvent,
    required this.arrivalAction,
    required this.windowedEvents,
    required this.pendingReviewEvent,
    required this.attendedEventsSection,
    this.weekEvents = const <GuestEventCard>[],
    this.nearYou = const DashboardSectionModel<List<Event>>.data(<Event>[]),
    this.following = const DashboardSectionModel<List<Event>>.data(<Event>[]),
  });

  /// A next booking and two later ones, whose shape Home loads in.
  static final sample = DashboardFullViewModel(
    upcomingEvents: const [],
    nextEvent: sampleEventCard(1),
    arrivalAction: null,
    windowedEvents: const [],
    pendingReviewEvent: null,
    attendedEventsSection: const DashboardSectionModel.loading(),
    weekEvents: [sampleEventCard(2), sampleEventCard(3)],
    nearYou: const DashboardSectionModel.loading(),
    following: const DashboardSectionModel.loading(),
  );

  /// Every booked event still to start, soonest first.
  final List<GuestEventCard> upcomingEvents;

  /// The booked event Home features: the first of [upcomingEvents].
  final GuestEventCard? nextEvent;

  /// The booked event whose check-in is open now, if any.
  final EventArrivalAction? arrivalAction;
  final List<DashboardCatchWindow> windowedEvents;
  final GuestEventCard? pendingReviewEvent;
  final DashboardSectionModel<List<GuestEventCard>> attendedEventsSection;

  /// The guest's other bookings this week, after [nextEvent].
  final List<GuestEventCard> weekEvents;

  /// Events this week in the guest's city that they have not booked.
  final DashboardSectionModel<List<Event>> nearYou;

  /// Coming events from organisers the guest follows, not booked yet.
  final DashboardSectionModel<List<Event>> following;
}

/// An attended event whose stay-in-touch window is still open. The card
/// carries no live counts, so the window shows no attendance tally.
class DashboardCatchWindow {
  const DashboardCatchWindow({
    required this.event,
    required this.windowClosesAt,
  });

  final GuestEventCard event;
  final DateTime windowClosesAt;
}

List<DashboardCatchWindow> dashboardCatchWindowsFromEvents(
  Iterable<GuestEventCard> events, {
  required DateTime now,
}) {
  final items =
      [
        for (final event in events)
          if (hasOpenCardSwipeWindow(event, now: now))
            DashboardCatchWindow(
              event: event,
              windowClosesAt: cardSwipeWindowClosesAt(event)!,
            ),
      ]..sort((a, b) {
        final expiry = a.windowClosesAt.compareTo(b.windowClosesAt);
        return expiry != 0
            ? expiry
            : a.event.eventId.compareTo(b.event.eventId);
      });
  return List.unmodifiable(items);
}

enum DashboardHomeScreenStatus { loading, error, empty, full }

enum DashboardHomeLiveState {
  idle('idle'),
  booked('booked'),
  eventDay('event_day'),
  windowOpen('window_open');

  const DashboardHomeLiveState(this.analyticsValue);

  final String analyticsValue;
}

enum DashboardHomeRetryTarget { userProfile, memberships, signedUpEvents }

class DashboardHomeLoadError {
  const DashboardHomeLoadError({
    required this.error,
    required this.retryTarget,
    this.uid,
  });

  final Object error;
  final DashboardHomeRetryTarget retryTarget;
  final String? uid;
}

/// The top bar's copy: a greeting with the guest's first name, and the
/// date with their city over it.
class DashboardHomeHeaderModel {
  const DashboardHomeHeaderModel._({this.userName, this.city});

  final String? userName;

  /// The city the guest set up, as the catalog labels it.
  final String? city;

  const factory DashboardHomeHeaderModel.empty() = DashboardHomeHeaderModel._;

  factory DashboardHomeHeaderModel.full({required UserProfile user}) =>
      DashboardHomeHeaderModel._(
        userName: user.greetingDisplayName,
        city: cityOptionByName(user.city)?.label ?? _trimmed(user.city),
      );

  /// The greeting; without the name while the guest's own profile is not read
  /// yet, so the title never claims anything about their plans.
  String title(AppLocalizations l10n, DateTime now) {
    final greeting = dashboardGreeting(l10n, now);
    return switch (userName) {
      null => greeting,
      final name =>
        l10n.dashboardDashboardFullViewModelTitleDashboardgreetingName(
          dashboardGreeting: greeting,
          name: name,
        ),
    };
  }
}

String? _trimmed(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class DashboardHomeScreenState {
  const DashboardHomeScreenState._({
    required this.status,
    required this.header,
    this.error,
    this.user,
    this.viewModel,
    this.followedOrganizerIds = const <String>[],
    this.notificationUid,
  });

  DashboardHomeScreenState.loading()
    : this._(
        status: DashboardHomeScreenStatus.loading,
        header: const DashboardHomeHeaderModel.empty(),
      );

  DashboardHomeScreenState.error(DashboardHomeLoadError error)
    : this._(
        status: DashboardHomeScreenStatus.error,
        header: const DashboardHomeHeaderModel.empty(),
        error: error,
      );

  DashboardHomeScreenState.empty({String? notificationUid})
    : this._(
        status: DashboardHomeScreenStatus.empty,
        header: const DashboardHomeHeaderModel.empty(),
        notificationUid: notificationUid,
      );

  DashboardHomeScreenState.full({
    required DashboardHomeHeaderModel header,
    required UserProfile user,
    required DashboardFullViewModel viewModel,
    required List<String> followedOrganizerIds,
  }) : this._(
         status: DashboardHomeScreenStatus.full,
         header: header,
         user: user,
         viewModel: viewModel,
         followedOrganizerIds: followedOrganizerIds,
         notificationUid: user.uid,
       );

  final DashboardHomeScreenStatus status;
  final DashboardHomeHeaderModel header;
  final DashboardHomeLoadError? error;
  final UserProfile? user;
  final DashboardFullViewModel? viewModel;
  final List<String> followedOrganizerIds;
  final String? notificationUid;
}

String dashboardGreeting(AppLocalizations l10n, DateTime now) {
  final hour = now.hour;
  if (hour < 12) return l10n.dashboardDashboardFullViewModelVisiblecopyMorning;
  if (hour < 17) {
    return l10n.dashboardDashboardFullViewModelVisiblecopyAfternoon;
  }
  return l10n.dashboardDashboardFullViewModelVisiblecopyEvening;
}

DashboardHomeLiveState dashboardHomeLiveStateFor(
  DashboardHomeScreenState state, {
  required DateTime now,
}) {
  if (state.status != DashboardHomeScreenStatus.full) {
    return DashboardHomeLiveState.idle;
  }

  final viewModel = state.viewModel;
  if (viewModel == null) return DashboardHomeLiveState.idle;
  if (viewModel.windowedEvents.isNotEmpty) {
    return DashboardHomeLiveState.windowOpen;
  }
  if (viewModel.arrivalAction != null ||
      viewModel.upcomingEvents.any(
        (event) => _isSameLocalDay(event.localStartTime, event.localTime(now)),
      )) {
    return DashboardHomeLiveState.eventDay;
  }
  if (viewModel.upcomingEvents.isNotEmpty) {
    return DashboardHomeLiveState.booked;
  }
  return DashboardHomeLiveState.idle;
}

/// The Home modules on screen, by their analytics names.
List<String> dashboardHomeModuleImpressionsFor(DashboardHomeScreenState state) {
  if (state.status == DashboardHomeScreenStatus.loading ||
      state.status == DashboardHomeScreenStatus.error) {
    return const <String>[];
  }

  final viewModel = state.viewModel;
  if (viewModel == null) return const ['idle_cta'];

  final modules = <String>[];
  if (viewModel.windowedEvents.isNotEmpty) {
    modules.add('catch_window');
  }
  if (viewModel.upcomingEvents.isNotEmpty ||
      viewModel.arrivalAction != null ||
      viewModel.pendingReviewEvent != null) {
    modules.add('focus_rail');
  }
  if (modules.isEmpty) {
    modules.add('idle_cta');
  }
  if (viewModel.nearYou.data?.isNotEmpty ?? false) {
    modules.add('near_you');
  }
  if (viewModel.following.data?.isNotEmpty ?? false) {
    modules.add('following');
  }
  return List.unmodifiable(modules);
}

bool _isSameLocalDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime _startOfDay(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// The end of Home's week: midnight after the seventh day from [now].
DateTime dashboardHomeWeekEnd(DateTime now) =>
    _startOfDay(now).add(const Duration(days: dashboardHomeWeekDays));

/// Events still to start, not booked and not cancelled, soonest first.
List<Event> _openEvents(
  Iterable<Event> events, {
  required Set<String> bookedEventIds,
  required DateTime now,
  required int limit,
  Set<String> excludedEventIds = const <String>{},
}) {
  final open =
      events
          .where(
            (event) =>
                event.startTime.isAfter(now) &&
                !event.isCancelled &&
                !bookedEventIds.contains(event.id) &&
                !excludedEventIds.contains(event.id),
          )
          .toList()
        ..sort((a, b) {
          final start = a.startTime.compareTo(b.startTime);
          return start != 0 ? start : a.id.compareTo(b.id);
        });
  return List.unmodifiable(open.take(limit));
}

DashboardFullViewModel buildDashboardFullViewModel({
  required List<GuestEventCard> signedUpEvents,
  String? uid,
  required AsyncValue<List<GuestEventCard>> attendedEventsAsync,
  AsyncValue<List<Review>> reviewsByUserAsync = const AsyncData<List<Review>>(
    [],
  ),
  AsyncValue<List<Event>> nearYouAsync = const AsyncData<List<Event>>([]),
  AsyncValue<List<Event>> followingAsync = const AsyncData<List<Event>>([]),
  DateTime? now,
}) {
  final effectiveNow = now ?? DateTime.now();
  final reviewsByUserState = catchAsyncStateFromAsyncValue(reviewsByUserAsync);

  final attendedEventsSection =
      DashboardSectionModel<List<GuestEventCard>>.from(attendedEventsAsync);

  // A booking stays the next one until its event ends, checked in or not. A
  // canceled event is nobody's plan any more.
  final going = signedUpEvents.where((event) => !event.isCancelled).toList();
  final upcomingEvents =
      [...going, ...?attendedEventsSection.data]
          .where(
            (event) =>
                !event.isCancelled &&
                (event.endTime ?? event.startTime).isAfter(effectiveNow),
          )
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  final nextEvent = upcomingEvents.firstOrNull;
  final weekEnd = dashboardHomeWeekEnd(effectiveNow);
  final weekEvents = [
    for (final event in upcomingEvents.skip(1))
      if (event.startTime.isBefore(weekEnd)) event,
  ];

  final windowedEvents = attendedEventsSection.data == null
      ? const <DashboardCatchWindow>[]
      : dashboardCatchWindowsFromEvents(
          attendedEventsSection.data!,
          now: effectiveNow,
        );
  final reviewedEventIds = reviewsByUserState.value
      ?.map((review) => review.eventId)
      .whereType<String>()
      .toSet();
  // Until the guest's reviews are read nobody knows which one is missing.
  final pendingReviewEvent =
      attendedEventsSection.data == null || reviewedEventIds == null
      ? null
      : _latestUnreviewedAttendedEvent(
          attendedEventsSection.data!,
          reviewedEventIds: reviewedEventIds,
          now: effectiveNow,
        );
  final arrivalAction = uid == null
      ? null
      : selectEventArrivalAction(signedUpEvents: going, now: effectiveNow);

  final bookedEventIds = {
    for (final event in [...signedUpEvents, ...?attendedEventsSection.data])
      event.eventId,
  };
  final following = DashboardSectionModel<List<Event>>.from(followingAsync);
  final followingEvents = following.data == null
      ? null
      : _openEvents(
          following.data!,
          bookedEventIds: bookedEventIds,
          now: effectiveNow,
          limit: dashboardHomeFollowingLimit,
        );
  final nearYou = DashboardSectionModel<List<Event>>.from(nearYouAsync);
  final nearYouEvents = nearYou.data == null
      ? null
      : _openEvents(
          nearYou.data!.where((event) => event.startTime.isBefore(weekEnd)),
          bookedEventIds: bookedEventIds,
          now: effectiveNow,
          limit: dashboardHomeNearYouLimit,
          // An event the followed list already shows is not repeated.
          excludedEventIds: {
            for (final event in followingEvents ?? const <Event>[]) event.id,
          },
        );

  return DashboardFullViewModel(
    upcomingEvents: upcomingEvents,
    nextEvent: nextEvent,
    arrivalAction: arrivalAction,
    windowedEvents: windowedEvents,
    pendingReviewEvent: pendingReviewEvent,
    attendedEventsSection: attendedEventsSection,
    weekEvents: List.unmodifiable(weekEvents),
    nearYou: nearYouEvents == null
        ? nearYou
        : DashboardSectionModel.data(nearYouEvents),
    following: followingEvents == null
        ? following
        : DashboardSectionModel.data(followingEvents),
  );
}

GuestEventCard? _latestUnreviewedAttendedEvent(
  List<GuestEventCard> attendedEvents, {
  required Set<String> reviewedEventIds,
  required DateTime now,
}) {
  final unreviewedEvents =
      attendedEvents
          // Checked in is not over: nobody rates a night they are still at.
          .where(
            (event) =>
                !event.isCancelled &&
                !(event.endTime ?? event.startTime).isAfter(now) &&
                !reviewedEventIds.contains(event.eventId),
          )
          .toList()
        ..sort(
          (a, b) =>
              (b.endTime ?? b.startTime).compareTo(a.endTime ?? a.startTime),
        );
  return unreviewedEvents.firstOrNull;
}

/// The discovery read behind "This week near you": the guest's city from
/// today to the end of Home's week. It starts at midnight so the query, and
/// its cache, stay the same all day; Home drops what has already started.
EventDiscoveryQuery? dashboardNearYouQuery(UserProfile user, DateTime now) {
  final city = cityOptionByName(user.city);
  if (city == null) return null;
  return EventDiscoveryQuery.forCity(
    marketId: city.effectiveMarketId,
    startAt: _startOfDay(now),
    endBefore: dashboardHomeWeekEnd(now),
    limit: dashboardHomeNearYouLimit * 2,
  );
}

/// Combines the guest's bookings, attended events and discovery reads into
/// the time-axis Home model.
@riverpod
DashboardFullViewModel dashboardFullViewModel(
  Ref ref, {
  required List<GuestEventCard> signedUpEvents,
  required UserProfile user,
  required String uid,
  required List<String> followedOrganizerIds,
}) {
  final now = ref.watch(dashboardNowProvider);
  final nearYouQuery = dashboardNearYouQuery(user, now);
  return buildDashboardFullViewModel(
    signedUpEvents: signedUpEvents,
    uid: uid,
    attendedEventsAsync: ref.watch(watchAttendedEventCardsProvider(uid)),
    reviewsByUserAsync: ref.watch(watchReviewsByUserProvider(uid)),
    nearYouAsync: nearYouQuery == null
        ? const AsyncData<List<Event>>([])
        : ref.watch(discoverableEventsProvider(nearYouQuery)),
    followingAsync: followedOrganizerIds.isEmpty
        ? const AsyncData<List<Event>>([])
        : ref
              .watch(
                exploreRecommendedEventsProvider(
                  ExploreRecommendationsQuery(
                    userId: uid,
                    followedOrganizerIds: followedOrganizerIds,
                  ),
                ),
              )
              .whenData(
                (candidates) => [
                  for (final candidate in candidates) candidate.event,
                ],
              ),
    now: now,
  );
}

/// Builds the route-level state for Dashboard Home.
///
/// The route widget only switches over this state and composes the body;
/// provider waves, retry targets, header copy, and empty/full selection live
/// here.
@riverpod
DashboardHomeScreenState dashboardHomeScreenState(Ref ref) {
  final userAsync = ref.watch(watchUserProfileProvider);

  return userAsync.when(
    loading: DashboardHomeScreenState.loading,
    error: (error, stackTrace) => DashboardHomeScreenState.error(
      DashboardHomeLoadError(
        error: error,
        retryTarget: DashboardHomeRetryTarget.userProfile,
      ),
    ),
    data: (user) {
      if (user == null) {
        return DashboardHomeScreenState.empty();
      }

      final followedOrganizerIdsAsync = ref.watch(
        currentUserFollowedOrganizerIdsProvider,
      );
      final signedUpEventsAsync = ref.watch(
        watchSignedUpEventCardsProvider(user.uid),
      );
      final followedOrganizerIdsState = catchAsyncStateFromAsyncValue(
        followedOrganizerIdsAsync,
      );
      final signedUpEventsState = catchAsyncStateFromAsyncValue(
        signedUpEventsAsync,
      );

      if (followedOrganizerIdsState.isLoading ||
          signedUpEventsState.isLoading) {
        return DashboardHomeScreenState.loading();
      }
      if (followedOrganizerIdsState.hasError) {
        return DashboardHomeScreenState.error(
          DashboardHomeLoadError(
            error: followedOrganizerIdsState.error!,
            retryTarget: DashboardHomeRetryTarget.memberships,
            uid: user.uid,
          ),
        );
      }
      if (signedUpEventsState.hasError) {
        return DashboardHomeScreenState.error(
          DashboardHomeLoadError(
            error: signedUpEventsState.error!,
            retryTarget: DashboardHomeRetryTarget.signedUpEvents,
            uid: user.uid,
          ),
        );
      }

      final signedUpEvents =
          signedUpEventsState.value ?? const <GuestEventCard>[];
      final followedOrganizerIds = [...?followedOrganizerIdsState.value]
        ..sort();
      final viewModel = ref.watch(
        dashboardFullViewModelProvider(
          signedUpEvents: signedUpEvents,
          user: user,
          uid: user.uid,
          followedOrganizerIds: followedOrganizerIds,
        ),
      );

      return DashboardHomeScreenState.full(
        header: DashboardHomeHeaderModel.full(user: user),
        user: user,
        viewModel: viewModel,
        followedOrganizerIds: followedOrganizerIds,
      );
    },
  );
}
