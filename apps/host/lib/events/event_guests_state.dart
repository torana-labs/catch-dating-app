import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where the guests screen is: reading, showing the lists, or unable to.
enum HostEventGuestsStatus { loading, ready, error }

/// Whether the guests' labels are complete, still being worked out, or could
/// not be read.
enum HostEventGuestLabels {
  ready,
  preparing,
  unavailable;

  /// The state of the labels' read: [insights] once read, [failed] when it
  /// could not be.
  static HostEventGuestLabels of(
    HostEventRosterInsights? insights, {
    required bool failed,
  }) => switch (insights?.sourceCoverage) {
    HostRosterInsightCoverage.exact => ready,
    HostRosterInsightCoverage.partial ||
    HostRosterInsightCoverage.missing => preparing,
    HostRosterInsightCoverage.invalidSource => unavailable,
    null => failed ? unavailable : ready,
  };
}

/// The guest lists the screen switches between.
enum HostEventGuestList { booked, asked, waitlist, cancelled }

/// One guest on one of the lists.
@immutable
class HostEventGuest {
  const HostEventGuest({
    required this.id,
    required this.name,
    this.uid,
    this.photoUrl,
    this.insight,
    this.offered = false,
    this.sortable = false,
    this.pile,
  });

  /// Stable across rebuilds: the attendee id, or the account for a guest
  /// who asked and has no attendee row yet.
  final String id;
  final String name;

  /// The guest's account, which letting in and offering a place need.
  final String? uid;
  final String? photoUrl;
  final HostEventRosterInsight? insight;

  /// A waitlisted guest who holds an open or accepted place offer.
  final bool offered;

  /// Someone who asked and can be put in a pile. A request with no attendee
  /// row yet can only be answered.
  final bool sortable;

  /// Where the team has put their request; null while it is to sort.
  final HostApplicationPile? pile;
}

/// Everything the guests screen shows, as plain values.
@immutable
class HostEventGuestsState {
  const HostEventGuestsState({
    required this.status,
    this.event,
    this.lists = const <HostEventGuestList, List<HostEventGuest>>{},
    this.labels = HostEventGuestLabels.ready,
    this.requests = const CatchAsyncState.data(null),
    this.error,
  });

  const HostEventGuestsState.loading()
    : this(status: HostEventGuestsStatus.loading);

  /// A list of the usual length, drawn grey while the real one loads.
  static final sample = HostEventGuestsState(
    status: HostEventGuestsStatus.ready,
    lists: {
      HostEventGuestList.booked: [
        for (var index = 0; index < 6; index++)
          HostEventGuest(
            id: 'loading-$index',
            name: CatchSkeleton.samplePersonName,
          ),
      ],
    },
  );

  final HostEventGuestsStatus status;
  final Event? event;
  final Map<HostEventGuestList, List<HostEventGuest>> lists;

  final HostEventGuestLabels labels;

  /// The read of who asked to join and who holds an offer. Until it answers,
  /// or when it fails, Asked and Waitlist say so instead of looking empty.
  final CatchAsyncState<void> requests;
  final Object? error;

  List<HostEventGuest> listOf(HostEventGuestList list) =>
      lists[list] ?? const <HostEventGuest>[];

  /// Those who asked, in one pile. To sort also holds the ones who cannot be
  /// put in a pile.
  List<HostEventGuest> askedIn(HostPileFilter filter) => [
    for (final guest in listOf(HostEventGuestList.asked))
      if (guest.pile == filter.pile) guest,
  ];

  /// How many answers wait to be sent.
  int get toSend =>
      askedIn(HostPileFilter.letIn).length +
      askedIn(HostPileFilter.notNow).length;

  /// Who is booked, and who would be once the In pile is let in.
  HostApplicationTally get tally {
    final capacity = event?.capacityLimit ?? 0;
    return HostApplicationTally(
      everyone: HostBalanceCount(
        alreadyIn: booked,
        letIn: askedIn(HostPileFilter.letIn).length,
        maybe: askedIn(HostPileFilter.maybe).length,
      ),
      places: capacity <= 0 ? null : capacity,
    );
  }

  /// Waiting guests who can be offered a place.
  List<HostEventGuest> get offerable => [
    for (final guest in listOf(HostEventGuestList.waitlist))
      if (guest.uid != null && !guest.offered) guest,
  ];

  int get booked => listOf(HostEventGuestList.booked).length;

  /// Waiting guests to offer the places left to, first in line first: those
  /// with an account and no open offer, as many as there are places.
  List<String> get offerAllUids {
    final left = placesLeft ?? 0;
    if (left <= 0) return const <String>[];
    return [for (final guest in offerable.take(left)) guest.uid!];
  }

  /// Places still free; null when the event sets no capacity.
  int? get placesLeft {
    final capacity = event?.capacityLimit ?? 0;
    return capacity <= 0 ? null : (capacity - booked).clamp(0, capacity);
  }
}

/// Which list the Guests view shows, which pile of requests, and who is
/// picked to act on together.
@immutable
class HostEventGuestPicks {
  const HostEventGuestPicks({
    this.list = HostEventGuestList.booked,
    this.pile = HostPileFilter.toSort,
    this.picked,
  });

  final HostEventGuestList list;

  /// The pile Asked shows.
  final HostPileFilter pile;

  /// The accounts picked; null while not picking.
  final Set<String>? picked;
}
