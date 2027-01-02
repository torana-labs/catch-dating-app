import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:flutter/foundation.dart';

/// Where event defaults are: reading, showing them, not written by the
/// server yet, or unable to read.
enum HostEventDefaultsStatus { loading, ready, missing, error }

/// Everything the event defaults screen shows, as plain values.
@immutable
class HostEventDefaultsState {
  const HostEventDefaultsState({
    required this.status,
    this.preferences,
    this.collectionMethods = OrganizerCollectionMethods.allOff,
    this.error,
  });

  const HostEventDefaultsState.loading()
    : this(status: HostEventDefaultsStatus.loading);

  /// The same state showing [shown], and [methods], instead, once it has
  /// anything to show.
  HostEventDefaultsState showing(
    ManagerEventSetupPreferences? shown, [
    OrganizerCollectionMethods? methods,
  ]) => HostEventDefaultsState(
    status: status,
    preferences: preferences == null ? null : shown ?? preferences,
    collectionMethods: methods ?? collectionMethods,
    error: error,
  );

  final HostEventDefaultsStatus status;

  /// The organizer's defaults for every new event. The hashes and revision
  /// a save is fenced on stay with the screen, which reads them from the
  /// defaults view when it saves.
  final ManagerEventSetupPreferences? preferences;

  /// How the organizer collects money; the defaults screens edit its
  /// payment link.
  final OrganizerCollectionMethods collectionMethods;
  final Object? error;
}

/// The saved place an organizer's defaults name, or null when none is named,
/// the places are not read yet, or it was removed from them.
OrganizerEventVenue? usualVenue(
  List<OrganizerEventVenue>? venues,
  String? venueId,
) => venues?.where((venue) => venue.venueId == venueId).firstOrNull;
