import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:meta/meta.dart';

/// What an organizer's owner lets each host do, and each host's agents, as
/// the organizer stores it. Only the server writes it.
@immutable
class OrganizerAccess {
  const OrganizerAccess({this.hosts, this.agentLimits = const {}});

  factory OrganizerAccess.fromOrganizer(Map<String, Object?> data) =>
      OrganizerAccess(
        hosts: _lists(data['hostPermissions']),
        agentLimits: _lists(data['hostAgentPermissions']) ?? const {},
      );

  /// Host uid to the permissions named for them; null while the owner has
  /// not chosen for anyone.
  final Map<String, List<String>>? hosts;

  /// Host uid to the most their agents may do. A host without an entry has
  /// no limit of their own on their agents.
  final Map<String, List<String>> agentLimits;

  /// The owner has not yet decided what anyone can do, so hosts keep what
  /// they had before permissions, less money and contact details.
  bool get isUnchecked => hosts == null;

  /// What the host [uid] can do. The owner needs no entry: ask the organizer
  /// who owns it first.
  Set<OrganizerPermission> hostCan(String uid) => organizerPermissionsFor(
    uid: uid,
    isOwner: false,
    isHost: true,
    hostPermissions: hosts,
  );

  /// The most the agents of the host [uid] may do; null when they may do all
  /// the host can, empty when the owner switched them off.
  Set<OrganizerPermission>? agentLimit(String uid) =>
      switch (agentLimits[uid]) {
        final names? => OrganizerPermission.parse(names),
        null => null,
      };

  static Map<String, List<String>>? _lists(Object? value) => switch (value) {
    final Map<Object?, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries)
        if ((key, value) case (final String uid, final List<Object?> names))
          uid: names.whereType<String>().toList(),
    },
    _ => null,
  };
}
