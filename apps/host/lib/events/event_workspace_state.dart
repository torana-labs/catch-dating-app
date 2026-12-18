import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:flutter/foundation.dart';

/// Where the event workspace is: reading the event, showing it, the event
/// is gone, or it could not be read.
enum HostEventWorkspaceStatus { loading, ready, missing, error }

/// The event screen's views, switched in place: Overview, and Guests, which
/// an event link names as `section=guests`. Live and Report are drill-downs
/// the header opens, not views.
enum HostEventView { overview, guests }

/// Everything the event workspace shows, as plain values.
@immutable
class HostEventWorkspaceState {
  const HostEventWorkspaceState({
    required this.status,
    this.event,
    this.newFaces,
    this.people = const <String>[],
    this.plan = const CatchAsyncState<int>.loading(),
    this.door = const CatchAsyncState<List<String>>.loading(),
    this.ticketSalesMinor,
    this.ticketsSold,
    this.arrivalReady,
    this.error,
  });

  const HostEventWorkspaceState.loading()
    : this(status: HostEventWorkspaceStatus.loading);

  final HostEventWorkspaceStatus status;
  final Event? event;

  /// Booked guests coming for the first time; null until the roster view
  /// has counted them. A poster detail: it stays hidden while it loads or
  /// when its read failed.
  final int? newFaces;

  /// Names of the first guests coming, for the poster; empty while they load
  /// or when their read failed.
  final List<String> people;

  /// Steps in tonight's plan, 0 when the event has none yet. Its row shows
  /// its own loading and failure, so a plan that has not loaded never reads
  /// as missing.
  final CatchAsyncState<int> plan;

  /// Names of the team members with access to the door tonight. Its row
  /// shows its own loading and failure, so a team that has not loaded never
  /// reads as nobody.
  final CatchAsyncState<List<String>> door;

  /// Ticket sales from the cached host report, in minor units; null when
  /// the report has not counted them.
  final num? ticketSalesMinor;

  /// Places booked, from the setup view's facts; null before they exist.
  final int? ticketsSold;

  /// Whether the arrival message is armed; null before the facts exist.
  final bool? arrivalReady;
  final Object? error;

  bool get planSet => (plan.value ?? 0) > 0;

  /// The door team's names once they have loaded; empty before.
  List<String> get doorNames => door.value ?? const <String>[];

  /// How many of the ready-for-tonight items are done.
  int get readyDone =>
      (planSet ? 1 : 0) +
      (doorNames.isNotEmpty ? 1 : 0) +
      (arrivalReady == true ? 1 : 0);

  /// The ready-for-tonight items: the plan, the door, the practice run and,
  /// once the setup view states it, the arrival message.
  int get readyTotal => arrivalReady == null ? 3 : 4;
}
