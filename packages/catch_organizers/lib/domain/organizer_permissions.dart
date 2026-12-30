/// What an organizer's owner can let each host do. The server decides every
/// request by the same names (`functions/src/platform/access/
/// organizerPermissions.ts`); the app reads them only to show what a host can
/// use.
enum OrganizerPermission {
  events,
  door,
  page,
  guests,
  contacts,
  messages,
  sales,
  money;

  /// Hosts on an organizer whose owner has not chosen yet keep what they had,
  /// less money and contact details.
  static const Set<OrganizerPermission> beforePermissions = {
    events,
    door,
    page,
    guests,
    messages,
  };

  /// The quick pick for someone who only works the door.
  static const Set<OrganizerPermission> doorPick = {door};

  /// The quick pick for someone who runs events.
  static const Set<OrganizerPermission> eventsPick = {
    events,
    door,
    page,
    guests,
    messages,
  };

  static final Set<OrganizerPermission> everything = Set.unmodifiable(values);

  /// [names] as permissions, without the ones this version doesn't know.
  static Set<OrganizerPermission> parse(Iterable<Object?> names) => withNeeds({
    for (final permission in values)
      if (names.contains(permission.name)) permission,
  });

  /// [held] with what its members need: contact details and messages mean
  /// nothing without the guest they belong to.
  static Set<OrganizerPermission> withNeeds(Set<OrganizerPermission> held) => {
    ...held,
    if (held.contains(contacts) || held.contains(messages)) guests,
  };

  /// [held] after one switch moves. Turning guests off also turns off what
  /// needs it.
  static Set<OrganizerPermission> toggled(
    Set<OrganizerPermission> held,
    OrganizerPermission permission, {
    required bool on,
  }) => on
      ? withNeeds({...held, permission})
      : {
          for (final item in held)
            if (item != permission &&
                !(permission == guests &&
                    (item == contacts || item == messages)))
              item,
        };
}

extension OrganizerPermissionNames on Set<OrganizerPermission> {
  /// These permissions by the server's names, in the order it keeps them.
  List<String> get names => [
    for (final permission in OrganizerPermission.values)
      if (contains(permission)) permission.name,
  ];
}

/// What [uid] can do, from an organizer's stored `hostPermissions` map: every
/// permission for the owner, none off the team, and for a host the ones
/// named for them.
Set<OrganizerPermission> organizerPermissionsFor({
  required String uid,
  required bool isOwner,
  required bool isHost,
  required Map<String, List<String>>? hostPermissions,
}) {
  if (isOwner) return OrganizerPermission.everything;
  if (!isHost) return const {};
  if (hostPermissions == null) return OrganizerPermission.beforePermissions;
  return OrganizerPermission.parse(hostPermissions[uid] ?? const []);
}
