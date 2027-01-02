import 'package:catch_consumer_app/settings/settings_account_state.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Saves one switch; [row] is its key, so a failure can stand over it.
typedef SettingsSavePreference =
    Future<void> Function({
      required Key row,
      required SettingsPreference preference,
      required bool value,
    });

/// Whether the switches can say what is chosen. They are left out of an
/// account that did not load or is not set up, and empty while it loads.
bool _showsSwitches(SettingsAccountState state) =>
    state.profile.status == SettingsProfileStatus.loaded ||
    state.profile.status == SettingsProfileStatus.loading;

/// WhatsApp permissions and the notification switches.
List<CatchSettingsEntry> settingsNotificationRows(
  AppLocalizations l10n,
  SettingsAccountState state, {
  required SettingsSavePreference onSave,
  required VoidCallback? onOpenWhatsApp,
}) {
  final switches = <(Key, String, SettingsPreference)>[
    (
      SettingsKeys.eventRemindersSwitch,
      l10n.safetySettingsScreenTitleEventReminders,
      SettingsPreference.eventReminders,
    ),
    (
      SettingsKeys.eventStatusUpdatesSwitch,
      l10n.safetySettingsScreenTitleEventChangesAndCancellations,
      SettingsPreference.eventStatusUpdates,
    ),
    (
      SettingsKeys.messagesSwitch,
      l10n.safetySettingsScreenTitleMessages,
      SettingsPreference.messages,
    ),
    (
      SettingsKeys.newCatchesSwitch,
      l10n.safetySettingsScreenTitleNewPicks,
      SettingsPreference.newCatches,
    ),
    (
      SettingsKeys.organizerUpdatesSwitch,
      l10n.safetySettingsScreenTitleOrganizerAnnouncements,
      SettingsPreference.organizerUpdates,
    ),
    (
      SettingsKeys.weeklyRoundupSwitch,
      l10n.safetySettingsScreenTitleWeeklyRoundup,
      SettingsPreference.weeklyDigest,
    ),
    (
      SettingsKeys.crossPathsInvitationsSwitch,
      l10n.safetySettingsScreenTitleCrossPathsInvitations,
      SettingsPreference.crossPathsInvitations,
    ),
  ];
  final locked = state.profile.status != SettingsProfileStatus.loaded;
  return [
    CatchLinkRow(
      key: SettingsKeys.whatsAppRow,
      title: l10n.messagingPermissionsTitle,
      support: l10n.messagingPermissionsSettingsHelp,
      onTap: onOpenWhatsApp,
    ),
    if (_showsSwitches(state))
      for (final (key, title, preference) in switches)
        CatchSettingRow(
          key: key,
          title: title,
          value: locked ? null : state.preferences.valueFor(preference),
          onChanged: locked
              ? null
              : (value) =>
                    onSave(row: key, preference: preference, value: value),
        ),
  ];
}

/// Who sees the guest and where, the filters after events, and the people the
/// guest blocked.
List<CatchSettingsEntry> settingsPrivacyRows(
  AppLocalizations l10n,
  SettingsAccountState state, {
  required SettingsSavePreference onSave,
  required VoidCallback? onOpenFilters,
  required VoidCallback? onOpenBlocked,
}) {
  final locked = state.profile.status != SettingsProfileStatus.loaded;
  return [
    if (_showsSwitches(state))
      CatchSettingRow(
        key: SettingsKeys.showInCrossPathsSwitch,
        title: l10n.safetySettingsScreenTitleShowInCrossPaths,
        support: l10n.safetySettingsScreenBodyShowInCrossPaths,
        value: locked ? null : state.preferences.showInCrossPaths,
        onChanged: locked
            ? null
            : (value) => onSave(
                row: SettingsKeys.showInCrossPathsSwitch,
                preference: SettingsPreference.showInCrossPaths,
                value: value,
              ),
      ),
    CatchLinkRow(
      key: SettingsKeys.filtersRow,
      title: l10n.settingsFiltersTitle,
      support: l10n.settingsFiltersSubtitle,
      onTap: onOpenFilters,
    ),
    CatchLinkRow(
      key: SettingsKeys.blockedRow,
      title: l10n.safetySettingsScreenTitleBlockedUsers,
      value: switch (state.blockedCount) {
        null => null,
        0 => l10n.settingsBlockedNone,
        final count => '$count',
      },
      onTap: onOpenBlocked,
    ),
  ];
}

/// The phone number the guest signs in with, where to ask for the app in the
/// next city, and last, deleting the account.
///
/// The guest's own records (plans, forms, memberships, reviews, payments) and
/// the Host app live on the You tab, and the email is edited with the
/// profile, so none of them repeat here.
List<CatchSettingsEntry> settingsAccountRows(
  AppLocalizations l10n,
  SettingsAccountState state, {
  required VoidCallback? onLaunchAccess,
  required VoidCallback? onDeleteAccount,
}) => [
  // Empty until it is known, so the rows under it stay where they are.
  if (state.profile.phoneNumber != null ||
      state.profile.status == SettingsProfileStatus.loading)
    CatchFactRow(
      key: SettingsKeys.phoneRow,
      label: l10n.safetySettingsScreenTitlePhoneNumber,
      value: state.profile.phoneNumber,
    ),
  CatchLinkRow(
    key: SettingsKeys.launchAccessRow,
    title: l10n.launchAccessLaunchAccessApplicationScreenTextJoinTheNextCity,
    support: l10n.launchAccessLaunchAccessApplicationScreenTextTellUsWhereYou,
    onTap: onLaunchAccess,
  ),
  CatchLinkRow(
    key: SettingsKeys.deleteAccountRow,
    title: l10n.safetySettingsScreenTitleDeleteAccount658588,
    destructive: true,
    busy: state.mutations.deletingAccount,
    onTap: onDeleteAccount,
  ),
];

/// [rows] with the notice [message] over the row with the key [over], which is
/// the one that failed.
List<CatchSettingsEntry> settingsRowsWithFailure(
  List<CatchSettingsEntry> rows,
  Map<Key, String> failures, {
  Map<Key, CatchNoticeAction> retries = const {},
}) => [
  for (final row in rows) ...[
    if (failures[row.key] case final message?)
      CatchNotice.inline(
        body: message,
        tone: CatchNoticeTone.danger,
        actions: [?retries[row.key]],
      ),
    row,
  ],
];
