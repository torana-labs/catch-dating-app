import 'package:catch_connections/domain/cross_paths_suggestion.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

enum ExploreStatus { loading, error, launching, empty, content }

/// Which read failed, so a retry restarts only that read.
enum ExploreRetryTarget { feed, organizers }

/// A group of events in the feed. On compact and medium windows the week
/// reads as [tonight], [thisWeekend] and [comingUp]; a window other than the
/// coming week, and every expanded window, is one [window] grid. So is a
/// search.
enum ExploreSectionKind { tonight, thisWeekend, comingUp, window }

/// One event in the feed: a Catch event, or one hosted elsewhere that links
/// out and never opens an event page.
@immutable
class ExploreEntry {
  const ExploreEntry.catchEvent(ExploreEventItem this.item) : external = null;

  const ExploreEntry.external(ExploreExternalEventItem this.external)
    : item = null;

  final ExploreEventItem? item;
  final ExploreExternalEventItem? external;

  String get id => item?.event.id ?? 'external:${external!.event.id}';
  DateTime get startTime => item?.event.startTime ?? external!.event.startTime;
}

@immutable
class ExploreSection {
  const ExploreSection({required this.kind, required this.entries});

  final ExploreSectionKind kind;
  final List<ExploreEntry> entries;
}

/// An organiser near the viewer with the follow control it shows.
@immutable
class ExploreOrganizerEntry {
  const ExploreOrganizerEntry({required this.organizer, required this.follow});

  final Organizer organizer;
  final ExploreOrganizerMembershipActionState follow;
}

/// A Cross Paths person beside the event they are going to. Explore shows at
/// most two, each for an event already in the feed.
@immutable
class ExploreCrossPathsEntry {
  const ExploreCrossPathsEntry({
    required this.suggestion,
    required this.item,
    required this.position,
  });

  final CrossPathsSuggestion suggestion;
  final ExploreEventItem item;

  /// Where the person sits among the people shown, for impressions.
  final int position;
}

/// At most two Cross Paths people, one card per person, each for an event
/// the feed lists.
List<ExploreCrossPathsEntry> exploreCrossPathsEntries(
  List<CrossPathsSuggestion> suggestions,
  List<ExploreEventItem> items,
) {
  final itemByEventId = {for (final item in items) item.event.id: item};
  final seenPeople = <String>{};
  final entries = <ExploreCrossPathsEntry>[];
  for (final suggestion in suggestions) {
    if (entries.length >= 2) break;
    final item = itemByEventId[suggestion.event.eventId];
    if (item == null || !seenPeople.add(suggestion.profile.uid)) continue;
    entries.add(
      ExploreCrossPathsEntry(
        suggestion: suggestion,
        item: item,
        position: entries.length,
      ),
    );
  }
  return List.unmodifiable(entries);
}

/// Everything Explore's body draws, built from the feed and organiser
/// compositions so the body reads no providers.
@immutable
class ExploreState {
  const ExploreState({
    required this.status,
    required this.city,
    required this.filters,
    required this.query,
    this.sections = const <ExploreSection>[],
    this.entries = const <ExploreEntry>[],
    this.organizers = const <ExploreOrganizerEntry>[],
    this.people = const <ExploreCrossPathsEntry>[],
    this.allForYou,
    this.forYou,
    this.mappableCount = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.error,
    this.retryTarget,
  });

  const ExploreState.loading({
    required this.city,
    required this.filters,
    required this.query,
  }) : status = ExploreStatus.loading,
       sections = const <ExploreSection>[],
       entries = const <ExploreEntry>[],
       organizers = const <ExploreOrganizerEntry>[],
       people = const <ExploreCrossPathsEntry>[],
       allForYou = null,
       forYou = null,
       mappableCount = 0,
       hasMore = false,
       isLoadingMore = false,
       error = null,
       retryTarget = null;

  /// Builds the screen from its reads. [now] places tonight and the weekend;
  /// [uid] and [authResolved] decide the organisers' follow controls.
  factory ExploreState.from({
    required CityData city,
    required ExploreFilterSelection filters,
    required String query,
    required CatchAsyncState<ExploreFeedViewModel> feed,
    required CatchAsyncState<ExploreViewModel> organizers,
    required DateTime now,
    required bool authResolved,
    required String? uid,
    List<CrossPathsSuggestion> crossPathsSuggestions =
        const <CrossPathsSuggestion>[],
    CatchAsyncState<List<ExploreEventRecommendation>>? recommendations,
  }) {
    if (exploreCityIsLaunching(city)) {
      return ExploreState(
        status: ExploreStatus.launching,
        city: city,
        filters: filters,
        query: query,
      );
    }
    final feedValue = feed.value;
    if (feed.hasError && feedValue == null) {
      return ExploreState(
        status: ExploreStatus.error,
        city: city,
        filters: filters,
        query: query,
        error: feed.error,
        retryTarget: ExploreRetryTarget.feed,
      );
    }
    if (feedValue == null) {
      return ExploreState.loading(city: city, filters: filters, query: query);
    }

    final entries = [
      for (final item in feedValue.items) ExploreEntry.catchEvent(item),
      for (final item in feedValue.externalItems) ExploreEntry.external(item),
    ]..sort((a, b) => a.startTime.compareTo(b.startTime));

    // Organisers are a quiet extra: while they load or fail the feed still
    // shows, and with a format picked only those listing it stay.
    final organizerValue = organizers.value;
    final formatOrganizerIds = filters.format == null
        ? null
        : {for (final item in feedValue.items) item.organizer.id};
    final organizerEntries = <ExploreOrganizerEntry>[
      for (final organizer
          in organizerValue?.allOrganizers ?? const <Organizer>[])
        if (organizer.isPubliclyBrowseable &&
            (formatOrganizerIds?.contains(organizer.id) ?? true))
          ExploreOrganizerEntry(
            organizer: organizer,
            follow: exploreOrganizerMembershipActionState(
              contentVisible: true,
              authResolved: authResolved,
              uid: uid,
              isFollowing:
                  organizerValue?.followedOrganizerIds.contains(organizer.id) ??
                  false,
            ),
          ),
    ];

    final mappable =
        feedValue.items
            .where((item) => item.event.hasExactStartingPoint)
            .length +
        feedValue.externalItems
            .where(
              (item) =>
                  item.event.latitude != null && item.event.longitude != null,
            )
            .length;

    final searching = query.trim().isNotEmpty;
    final picks = exploreForYou(
      recommendations?.value,
      uid: uid,
      filters: filters,
      searching: searching,
    );
    final sections = searching
        ? [
            if (entries.isNotEmpty)
              ExploreSection(
                kind: ExploreSectionKind.window,
                entries: List.unmodifiable(entries),
              ),
          ]
        : exploreSections(entries, filters.timeFilter, now);
    final shown = exploreWithoutRepeats(sections, picks);

    return ExploreState(
      status: entries.isEmpty && organizerEntries.isEmpty
          ? ExploreStatus.empty
          : ExploreStatus.content,
      city: city,
      filters: filters,
      query: query,
      entries: List.unmodifiable(entries),
      sections: shown.sections,
      organizers: List.unmodifiable(organizerEntries),
      people: exploreCrossPathsEntries(crossPathsSuggestions, feedValue.items),
      allForYou: picks,
      forYou: shown.forYou,
      mappableCount: mappable,
      hasMore: feedValue.hasMore,
      isLoadingMore: feedValue.isLoadingMore,
    );
  }

  final ExploreStatus status;
  final CityData city;
  final ExploreFilterSelection filters;
  final String query;

  /// The feed grouped for compact and medium windows.
  final List<ExploreSection> sections;

  /// The whole feed in start order, the expanded grid.
  final List<ExploreEntry> entries;
  final List<ExploreOrganizerEntry> organizers;

  /// Cross Paths people for events in the feed; empty while searching.
  final List<ExploreCrossPathsEntry> people;

  /// Events picked for a signed-in viewer from the organisers they follow.
  /// Null hides the rail: signed out, still reading, failed, searching, or
  /// nothing picked.
  final List<ExploreEventRecommendation>? allForYou;

  /// [allForYou] on compact and medium windows, where it follows the first
  /// of [sections]: without what that group already shows.
  final List<ExploreEventRecommendation>? forYou;

  /// Events with a place on the map; the map opens only when there are some.
  final int mappableCount;
  final bool hasMore;
  final bool isLoadingMore;
  final Object? error;
  final ExploreRetryTarget? retryTarget;

  bool get searching => query.trim().isNotEmpty;
  CatchFormat? get format => filters.format;

  /// Choices from the Filters sheet (distance, followed organisers, rating,
  /// activity, area); the time and format chips are not counted.
  int get sheetFilterCount => activeExploreFilterCount(
    filters.copyWith(timeFilter: defaultExploreTimeFilter),
  );
}

/// The "For you" picks Explore shows, or null to hide the rail. A picked
/// format keeps only its own events; the time chips do not narrow it, since
/// the picks look ahead past the week. With nothing picked the rail hides:
/// Explore has plenty else to show.
List<ExploreEventRecommendation>? exploreForYou(
  List<ExploreEventRecommendation>? recommendations, {
  required String? uid,
  required ExploreFilterSelection filters,
  required bool searching,
}) {
  if (uid == null || searching || recommendations == null) return null;
  final format = filters.format;
  final picks = [
    for (final recommendation in recommendations)
      if (format == null ||
          catchFormatForActivity(recommendation.event.activityKind) == format)
        recommendation,
  ];
  return picks.isEmpty ? null : List.unmodifiable(picks);
}

/// The feed grouped for compact and medium windows. The coming week reads as
/// Tonight (always, so an empty evening says so), then This weekend and
/// Coming up in the order their first event starts; any other window is one
/// group.
List<ExploreSection> exploreSections(
  List<ExploreEntry> entries,
  ExploreTimeFilter timeFilter,
  DateTime now,
) {
  if (timeFilter != ExploreTimeFilter.thisWeek) {
    return [
      ExploreSection(
        kind: timeFilter == ExploreTimeFilter.tonight
            ? ExploreSectionKind.tonight
            : ExploreSectionKind.window,
        entries: List.unmodifiable(entries),
      ),
    ];
  }
  final tonight = exploreTimeWindowFor(ExploreTimeFilter.tonight, now);
  final weekend = exploreWeekendWindow(now);
  final tonightEntries = <ExploreEntry>[];
  final weekendEntries = <ExploreEntry>[];
  final laterEntries = <ExploreEntry>[];
  for (final entry in entries) {
    if (tonight.contains(entry.startTime)) {
      tonightEntries.add(entry);
    } else if (weekend.contains(entry.startTime)) {
      weekendEntries.add(entry);
    } else {
      laterEntries.add(entry);
    }
  }
  final rest =
      [
        if (weekendEntries.isNotEmpty)
          ExploreSection(
            kind: ExploreSectionKind.thisWeekend,
            entries: List.unmodifiable(weekendEntries),
          ),
        if (laterEntries.isNotEmpty)
          ExploreSection(
            kind: ExploreSectionKind.comingUp,
            entries: List.unmodifiable(laterEntries),
          ),
      ]..sort(
        (a, b) =>
            a.entries.first.startTime.compareTo(b.entries.first.startTime),
      );
  return List.unmodifiable([
    ExploreSection(
      kind: ExploreSectionKind.tonight,
      entries: List.unmodifiable(tonightEntries),
    ),
    ...rest,
  ]);
}

/// The groups and picks of a phone's feed, top to bottom, with each event
/// shown once: the picks leave out what the first group above them shows, and
/// the later groups leave out the picks.
({List<ExploreSection> sections, List<ExploreEventRecommendation>? forYou})
exploreWithoutRepeats(
  List<ExploreSection> sections,
  List<ExploreEventRecommendation>? picks,
) {
  if (picks == null || sections.isEmpty) {
    return (sections: List.unmodifiable(sections), forYou: picks);
  }
  final first = {for (final entry in sections.first.entries) entry.id};
  final forYou = [
    for (final pick in picks)
      if (!first.contains(pick.event.id)) pick,
  ];
  final picked = {for (final pick in forYou) pick.event.id};
  return (
    sections: List.unmodifiable([
      sections.first,
      for (final section in sections.skip(1))
        if ([
              for (final entry in section.entries)
                if (!picked.contains(entry.id)) entry,
            ]
            case final entries when entries.isNotEmpty)
          ExploreSection(
            kind: section.kind,
            entries: List.unmodifiable(entries),
          ),
    ]),
    forYou: forYou.isEmpty ? null : List.unmodifiable(forYou),
  );
}

/// Friday six in the evening to three on Monday morning: the coming weekend,
/// or the one under way.
ExploreTimeWindow exploreWeekendWindow(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final daysBackToFriday = (now.weekday - DateTime.friday) % 7;
  final thisFriday = today.subtract(Duration(days: daysBackToFriday));
  final current = ExploreTimeWindow(
    start: thisFriday.add(const Duration(hours: 18)),
    end: thisFriday.add(const Duration(days: 3, hours: 3)),
  );
  if (now.isBefore(current.end) && daysBackToFriday <= 3) return current;
  final nextFriday = thisFriday.add(const Duration(days: 7));
  return ExploreTimeWindow(
    start: nextFriday.add(const Duration(hours: 18)),
    end: nextFriday.add(const Duration(days: 3, hours: 3)),
  );
}

/// Account-only controls (Saved, Follow) show once the session is known and
/// someone is signed in.
bool exploreShowsAccountControls({
  required bool authResolved,
  required String? uid,
}) => authResolved && uid != null;

/// The cities Explore can show and the one it shows now.
class ExploreCityPickerState {
  const ExploreCityPickerState._({
    required this.selectedCity,
    required this.cities,
    required this.enabled,
  });

  factory ExploreCityPickerState.from({
    required CityData selectedCity,
    required Iterable<CityData> cities,
    required bool cityListLoading,
    required Object? cityListError,
  }) {
    final cityOptions = List<CityData>.unmodifiable(cities);
    return ExploreCityPickerState._(
      selectedCity: selectedCity,
      cities: cityOptions,
      enabled:
          !cityListLoading && cityListError == null && cityOptions.isNotEmpty,
    );
  }

  final CityData selectedCity;
  final List<CityData> cities;
  final bool enabled;
}

/// A city Explore lists but where events have not started yet: one marked
/// waitlist or launching. A city without a lifecycle is treated as open, so
/// older config never hides its events.
bool exploreCityIsLaunching(CityData city) =>
    const {'waitlist', 'launching'}.contains(city.effectiveLifecycle);

/// What did not go through on Explore, each shown where it happened until the
/// viewer tries again.
@immutable
class ExploreFailures {
  const ExploreFailures({this.refresh, this.more, this.follow, this.location});

  /// Pulling down kept the events that were there.
  final Object? refresh;

  /// "Show more" added nothing.
  final Object? more;
  final ({String organizerId, Object error})? follow;

  /// A distance chosen in the Filters sheet, which closed before it was set.
  final DeviceLocationFailure? location;
}
