part of 'settings_screen.dart';

typedef SettingsSavePreference =
    Future<void> Function({
      required SettingsPreference preference,
      required bool value,
    });

/// One saved preference as a row and its switch. The whole row flips the
/// switch; a null save locks it while a change is on its way.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.switchKey,
    required this.contract,
    required this.title,
    required this.value,
    required this.onChanged,
    this.note,
  });

  final Key switchKey;
  final CatchContractFieldConstraints contract;
  final String title;

  /// What the switch does, under the title; it wraps.
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return CatchIndexRow(
      title: title,
      meta: note,
      density: CatchIndexRowSize.regular,
      trailing: CatchToggleInput(
        key: switchKey,
        value: value,
        onChanged: onChanged,
        semanticLabel: title,
        contract: contract,
      ),
      onTap: onChanged == null ? null : () => onChanged(!value),
    );
  }
}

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
          (
            SettingsKeys.weeklyDigestSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsWeeklyDigest,
            l10n.safetySettingsScreenTitleEmailUpdates,
            SettingsPreference.weeklyDigest,
          ),
        ];
    return CatchSection(
      title: l10n.settingsNotificationsTitle,
      children: [
        CatchIndexRow(
          key: SettingsKeys.whatsAppRow,
          title: l10n.messagingPermissionsTitle,
          meta: l10n.messagingPermissionsSettingsHelp,
          density: CatchIndexRowSize.regular,
          chevron: true,
          onTap: onOpenWhatsApp,
        ),
        for (final (key, contract, title, preference) in switches)
          SettingsSwitchRow(
            switchKey: key,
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

/// Which profile answers reach other guests (#2493, FIX-8). Organisers
/// never see these answers, so the switches speak only of guests.
class SettingsProfileAnswersSection extends StatelessWidget {
  const SettingsProfileAnswersSection({
    super.key,
    required this.state,
    required this.preferenceChangesBlocked,
    required this.onSave,
  });

  final SettingsAccountState state;
  final bool preferenceChangesBlocked;
  final SettingsSavePreference onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final answers =
        <(Key, CatchContractFieldConstraints, String, SettingsPreference)>[
          (
            SettingsKeys.showReligionSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsHideReligion,
            l10n.safetySettingsScreenTitleProfileAnswerReligion,
            SettingsPreference.showReligion,
          ),
          (
            SettingsKeys.showRelationshipGoalSwitch,
            CatchContractConstraints
                .updateUserProfilePatchPrefsHideRelationshipGoal,
            l10n.safetySettingsScreenTitleProfileAnswerRelationshipGoal,
            SettingsPreference.showRelationshipGoal,
          ),
          (
            SettingsKeys.showDrinkingSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsHideDrinking,
            l10n.safetySettingsScreenTitleProfileAnswerDrinking,
            SettingsPreference.showDrinking,
          ),
          (
            SettingsKeys.showSmokingSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsHideSmoking,
            l10n.safetySettingsScreenTitleProfileAnswerSmoking,
            SettingsPreference.showSmoking,
          ),
          (
            SettingsKeys.showChildrenSwitch,
            CatchContractConstraints.updateUserProfilePatchPrefsHideChildren,
            l10n.safetySettingsScreenTitleProfileAnswerChildren,
            SettingsPreference.showChildren,
          ),
        ];

    return CatchSection(
      title: l10n.safetySettingsScreenTitleProfileAnswers,
      children: [
        for (final (key, contract, title, preference) in answers)
          SettingsSwitchRow(
            switchKey: key,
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
