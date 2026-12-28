import 'package:catch_host_app/organizer/team/access_copy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';

/// How much of a host's own access their agents get.
enum AgentLimit {
  same,
  limited,
  off;

  /// The choice a stored limit stands for: none, an empty one, or a list.
  static AgentLimit of(Set<OrganizerPermission>? stored) => stored == null
      ? same
      : stored.isEmpty
      ? off
      : limited;
}

/// [displayName] as a sentence about one person uses it: their first name.
/// Someone who has not given Host a name keeps the placeholder whole.
String organizerFirstName(String displayName) {
  final name = displayName.trim();
  return name == Brand.storesHostAppName ? name : name.split(' ').first;
}

/// The owner's name as the team shows it, for telling a host who to ask.
String organizerOwnerName(Organizer organizer) =>
    organizer.displayHostProfiles
        .where((host) => organizer.isOwnedBy(host.uid))
        .firstOrNull
        ?.displayName ??
    organizer.displayHostName;

/// What a host can do in a few words, for their row on the team.
String organizerAccessSummary(
  AppLocalizations l10n,
  Set<OrganizerPermission> can,
) {
  bool same(Set<OrganizerPermission> pick) =>
      pick.length == can.length && can.containsAll(pick);
  if (can.isEmpty) return l10n.hostOrganizerAccessNothing;
  if (same(OrganizerPermission.everything)) {
    return l10n.hostOrganizerAccessEverything;
  }
  if (same(OrganizerPermission.eventsPick)) {
    return l10n.hostOrganizerAccessRunsEvents;
  }
  if (same(OrganizerPermission.doorPick)) {
    return l10n.hostOrganizerAccessRunsDoor;
  }
  return l10n.hostOrganizerAccessCount(
    count: can.length,
    total: OrganizerPermission.values.length,
  );
}
