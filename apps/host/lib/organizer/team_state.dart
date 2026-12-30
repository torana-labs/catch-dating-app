import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:flutter/foundation.dart';

/// The team as plain values: who is on it, who is looking, and what each
/// host can do.
@immutable
class OrganizerTeamState {
  const OrganizerTeamState({
    required this.organizer,
    required this.currentUid,
    this.access,
    this.accessFailed = false,
  });

  final Organizer organizer;
  final String currentUid;

  /// Null for anyone but the owner, and when it could not be read.
  final OrganizerAccess? access;

  /// What the hosts can do could not be read; the people themselves were.
  final bool accessFailed;

  List<OrganizerHostProfile> get hosts => organizer.displayHostProfiles;

  /// Only the owner adds, removes and hands over.
  bool get isOwner => organizer.isOwnedBy(currentUid);

  /// Nobody but the person looking.
  bool get alone => hosts.every((host) => host.uid == currentUid);
}
