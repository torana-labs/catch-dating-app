part of 'settings_screen.dart';

typedef SettingsSavePreference =
    Future<void> Function({
      required SettingsPreference preference,
      required bool value,
    });

/// WhatsApp permissions and the notification switches. Writes go through the
/// screen's save.
class SettingsNotificationsSection extends StatelessWidget {
  const SettingsNotificationsSection({
    super.key,
    required this.state,
    required this.preferenceChangesBlocked,
    required this.onSave,
    required this.onOpenWhatsApp,
  });

  final SettingsAccountState state;
  final bool preferenceChangesBlocked;
  final SettingsSavePreference onSave;
  final VoidCallback? onOpenWhatsApp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final switches =
        <(Key, CatchContractFieldConstraints, String, SettingsPreference)>[
          (
            SettingsKeys.eventRemindersSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsEventReminders,
            l10n.safetySettingsScreenTitleEventReminders,
            SettingsPreference.eventReminders,
          ),
          (
            SettingsKeys.eventStatusUpdatesSwitch,
            CatchContractConstraints
                .updateUserProfilePatchPrefsRunStatusUpdates,
            l10n.safetySettingsScreenTitleEventChangesAndCancellations,
            SettingsPreference.eventStatusUpdates,
          ),
          (
            SettingsKeys.messagesSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsMessages,
            l10n.safetySettingsScreenTitleMessages,
            SettingsPreference.messages,
          ),
          (
            SettingsKeys.organizerUpdatesSwitch,
            CatchContractConstraints
                .updateUserProfilePatchPrefsOrganizerUpdates,
            l10n.safetySettingsScreenTitleOrganizerAnnouncements,
            SettingsPreference.organizerUpdates,
          ),
          (
            SettingsKeys.weeklyRoundupSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsWeeklyDigest,
            l10n.safetySettingsScreenTitleWeeklyRoundup,
            SettingsPreference.weeklyDigest,
          ),
          (
            SettingsKeys.crossPathsInvitationsSwitch,
            CatchContractConstraints
                .updateUserProfilePatchPrefsCrossPathsInvitations,
            l10n.safetySettingsScreenTitleCrossPathsInvitations,
            SettingsPreference.crossPathsInvitations,
          ),
          (
            SettingsKeys.newCatchesSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsNewCatches,
            l10n.safetySettingsScreenTitlePushNotifications,
            SettingsPreference.newCatches,
          ),
        ];
    return CatchSection(
      container: CatchSectionVariant.menu,
      title: l10n.settingsNotificationsTitle,
      children: [
        CatchLinkRow(
          key: SettingsKeys.whatsAppRow,
          title: l10n.messagingPermissionsTitle,
          support: l10n.messagingPermissionsSettingsHelp,
          onTap: onOpenWhatsApp,
        ),
        for (final (key, contract, title, preference) in switches)
          CatchSettingRow(
            key: key,
            contract: contract,
            title: title,
            value: state.preferences.valueFor(preference),
            onChanged: preferenceChangesBlocked
                ? null
                : (value) => onSave(preference: preference, value: value),
          ),
      ],
    );
  }
}
