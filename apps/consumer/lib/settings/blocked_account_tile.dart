part of 'settings_screen.dart';

/// Who sees the guest and where, the profile switches others see, host
/// analytics on the host app, the filters after events, and the accounts
/// the guest blocked, each with its unblock.
class SettingsPrivacySection extends StatelessWidget {
  const SettingsPrivacySection({
    super.key,
    required this.state,
    required this.preferenceChangesBlocked,
    required this.onSave,
    required this.onRetryBlocked,
    required this.onUnblock,
    this.enabled = true,
    this.hostAnalyticsValue,
    this.onHostAnalytics,
    this.onOpenFilters,
  });

  final SettingsAccountState state;
  final bool preferenceChangesBlocked;
  final bool enabled;
  final SettingsSavePreference onSave;

  /// Null hides the host analytics row: only the host app asks.
  final String? hostAnalyticsValue;
  final VoidCallback? onHostAnalytics;

  /// Null hides the filters row: the host app has no filters.
  final VoidCallback? onOpenFilters;
  final VoidCallback? onRetryBlocked;
  final ValueChanged<String> onUnblock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final blocked = state.blockedAccounts;
    final unblocking = state.mutations.unblocking;
    final hostAnalyticsValue = this.hostAnalyticsValue;
    final count = blocked.count;
    return CatchSection(
      title: l10n.safetySettingsScreenTitlePrivacySafety,
      children: [
        CatchIndexRow(
          title: l10n.safetySettingsScreenTitleWhoCanSeeYou,
          subtitle: l10n.safetySettingsScreenBodyRunnersOnMyEvents,
          density: CatchIndexRowSize.regular,
          onTap: null,
        ),
        SettingsSwitchRow(
          switchKey: SettingsKeys.showInCrossPathsSwitch,
          contract: CatchContractConstraints
              .updateUserProfilePatchPrefsShowInCrossPaths,
          title: l10n.safetySettingsScreenTitleShowInCrossPaths,
          note: l10n.safetySettingsScreenBodyShowInCrossPaths,
          value: state.preferences.showInCrossPaths,
          onChanged: preferenceChangesBlocked
              ? null
              : (value) => onSave(
                  preference: SettingsPreference.showInCrossPaths,
                  value: value,
                ),
        ),
        SettingsSwitchRow(
          switchKey: SettingsKeys.showOnMapSwitch,
          contract:
              CatchContractConstraints.updateUserProfilePatchPrefsShowOnMap,
          title: l10n.safetySettingsScreenTitleShowMeOnMap,
          value: state.preferences.showOnMap,
          onChanged: preferenceChangesBlocked
              ? null
              : (value) => onSave(
                  preference: SettingsPreference.showOnMap,
                  value: value,
                ),
        ),
        if (onOpenFilters case final onOpenFilters)
          CatchIndexRow(
            key: SettingsKeys.filtersRow,
            title: l10n.settingsFiltersTitle,
            subtitle: l10n.settingsFiltersSubtitle,
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: enabled ? onOpenFilters : null,
          ),
        if (hostAnalyticsValue != null)
          CatchIndexRow(
            key: const ValueKey('host-analytics-privacy'),
            title: l10n.hostAnalyticsPrivacyTitle,
            value: hostAnalyticsValue,
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: onHostAnalytics,
          ),
        CatchIndexRow(
          key: SettingsKeys.blockedRow,
          title: l10n.safetySettingsScreenTitleBlockedUsers,
          value: switch (count) {
            null => null,
            0 => l10n.settingsBlockedNone,
            final count => '$count',
          },
          density: CatchIndexRowSize.regular,
          onTap: null,
        ),
        ...switch (blocked.status) {
          SettingsBlockedAccountsStatus.loading => const [
            BlockedAccountsSkeleton(),
          ],
          SettingsBlockedAccountsStatus.error => [
            CatchLocalizedErrorState(
              blocked.error!,
              mode: CatchErrorStateMode.compact,
              onRetry: onRetryBlocked,
            ),
          ],
          SettingsBlockedAccountsStatus.empty => const <Widget>[],
          SettingsBlockedAccountsStatus.content => [
            for (final row in blocked.rows)
              CatchIndexRow(
                key: SettingsKeys.unblockButton(row.uid),
                leading: CatchAvatar.system(
                  size: CatchAvatarSize.sm,
                  name: row.name,
                  imageUrl: row.imageUrl,
                ),
                title: row.name,
                subtitle: row.metaLine,
                density: CatchIndexRowSize.regular,
                action: CatchIndexRowAction(
                  label: l10n.safetySettingsScreenLabelUnblock,
                  onPressed: enabled && !unblocking
                      ? () => onUnblock(row.uid)
                      : null,
                ),
                onTap: null,
              ),
          ],
        },
      ],
    );
  }
}

/// Blocked accounts still loading: two of their rows as placeholders.
class BlockedAccountsSkeleton extends StatelessWidget {
  const BlockedAccountsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchSkeleton.content(
      child: CatchStack(
        children: [
          for (var index = 0; index < 2; index++)
            CatchIndexRow(
              leading: CatchAvatar.system(
                size: CatchAvatarSize.sm,
                name: context.l10n.safetySettingsScreenTitleBlockedUsers,
              ),
              title: context.l10n.safetySettingsScreenTitleBlockedUsers,
              subtitle: context.l10n.safetySettingsScreenLabelUnblock,
              density: CatchIndexRowSize.regular,
              onTap: null,
            ),
        ],
      ),
    );
  }
}
