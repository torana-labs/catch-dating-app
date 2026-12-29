import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';

/// The words for each thing an owner lets a host do. Every permission has its
/// own string, so a translator sees whole sentences.
extension OrganizerPermissionCopy on OrganizerPermission {
  /// What a screen says to a host who may not use it.
  String lockedTitle(AppLocalizations l10n) => switch (this) {
    OrganizerPermission.events => l10n.hostOrganizerLockedTitleEvents,
    OrganizerPermission.door => l10n.hostOrganizerLockedTitleDoor,
    OrganizerPermission.page => l10n.hostOrganizerLockedTitlePage,
    OrganizerPermission.guests => l10n.hostOrganizerLockedTitleGuests,
    OrganizerPermission.contacts => l10n.hostOrganizerLockedTitleContacts,
    OrganizerPermission.messages => l10n.hostOrganizerLockedTitleMessages,
    OrganizerPermission.sales => l10n.hostOrganizerLockedTitleSales,
    OrganizerPermission.money => l10n.hostOrganizerLockedTitleMoney,
  };

  /// The name of its switch.
  String switchName(AppLocalizations l10n) => switch (this) {
    OrganizerPermission.events => l10n.hostOrganizerAccessNameEvents,
    OrganizerPermission.door => l10n.hostOrganizerAccessNameDoor,
    OrganizerPermission.page => l10n.hostOrganizerAccessNamePage,
    OrganizerPermission.guests => l10n.hostOrganizerAccessNameGuests,
    OrganizerPermission.contacts => l10n.hostOrganizerAccessNameContacts,
    OrganizerPermission.messages => l10n.hostOrganizerAccessNameMessages,
    OrganizerPermission.sales => l10n.hostOrganizerAccessNameSales,
    OrganizerPermission.money => l10n.hostOrganizerAccessNameMoney,
  };

  /// What turning it on lets them do.
  String switchDetail(AppLocalizations l10n) => switch (this) {
    OrganizerPermission.events => l10n.hostOrganizerAccessDetailEvents,
    OrganizerPermission.door => l10n.hostOrganizerAccessDetailDoor,
    OrganizerPermission.page => l10n.hostOrganizerAccessDetailPage,
    OrganizerPermission.guests => l10n.hostOrganizerAccessDetailGuests,
    OrganizerPermission.contacts => l10n.hostOrganizerAccessDetailContacts,
    OrganizerPermission.messages => l10n.hostOrganizerAccessDetailMessages,
    OrganizerPermission.sales => l10n.hostOrganizerAccessDetailSales,
    OrganizerPermission.money => l10n.hostOrganizerAccessDetailMoney,
  };

  /// What it lets their agents do.
  String agentLimitDetail(AppLocalizations l10n, {required String name}) =>
      switch (this) {
        OrganizerPermission.events => l10n.hostOrganizerAgentLimitDetailEvents(
          name: name,
        ),
        OrganizerPermission.door => l10n.hostOrganizerAgentLimitDetailDoor,
        OrganizerPermission.contacts =>
          l10n.hostOrganizerAgentLimitDetailContacts,
        OrganizerPermission.messages =>
          l10n.hostOrganizerAgentLimitDetailMessages(name: name),
        OrganizerPermission.sales => l10n.hostOrganizerAgentLimitDetailSales,
        OrganizerPermission.money => l10n.hostOrganizerAgentLimitDetailMoney,
        _ => switchDetail(l10n),
      };
}
