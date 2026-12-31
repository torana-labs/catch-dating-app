import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_host_app/organizer/settings_usage_sharing_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Settings: your profile, what to tell you about, the organizers you run,
/// your account, then Sign out.
class OrganizerSettingsBody extends StatelessWidget {
  const OrganizerSettingsBody({
    super.key,
    required this.state,
    required this.onAction,
    required this.onMessages,
    required this.onUsageSharing,
    this.onRetry,
  });

  final OrganizerSettingsState state;
  final ValueChanged<OrganizerSettingsAction> onAction;
  final ValueChanged<bool> onMessages;
  final ValueChanged<bool> onUsageSharing;

  /// Reads the account and the host profile again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messagesOn = state.messagesOn;
    final organizers = state.organizerNames;
    final busy = state.busy;
    return CatchPageBody.screen(
      children: [
        if (state.accountError case final error?)
          CatchLocalizedErrorBanner(
            error,
            key: const ValueKey<String>('settings-account-error'),
            context: AppErrorContext.profile,
            onRetry: onRetry,
          ),
        CatchSection(
          container: CatchSectionVariant.menu,
          title: l10n.hostOrganizerSettingsProfileTitle,
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('settings-row-name'),
              title: l10n.hostOrganizerSettingsNameAndBio,
              end: CatchRowEnd.value(state.name),
              onTap: busy || !state.profileRead
                  ? null
                  : () => onAction(OrganizerSettingsAction.editName),
            ),
            if (state.hasProfile)
              CatchIndexRow(
                key: const ValueKey<String>('settings-row-profile-preview'),
                title: l10n.hostOrganizerSettingsSeeProfile,
                subtitle: l10n.hostOrganizerSettingsSeeProfileNote,
                end: const CatchRowEnd.opens(),
                onTap: busy
                    ? null
                    : () => onAction(OrganizerSettingsAction.previewProfile),
              ),
            if (state.phone case final phone?)
              CatchIndexRow(
                title: l10n.hostOrganizerSettingsPhone,
                end: CatchRowEnd.value(phone),
                onTap: null,
              ),
          ],
        ),
        if (messagesOn != null)
          CatchSection(
            container: CatchSectionVariant.menu,
            title: l10n.hostOrganizerSettingsNotifyTitle,
            children: [
              CatchIndexRow(
                title: l10n.hostOrganizerSettingsNotifyMessages,
                subtitle: l10n.hostOrganizerSettingsNotifyKicker,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('settings-notify-messages'),
                    value: messagesOn,
                    semanticLabel: l10n.hostOrganizerSettingsNotifyMessages,
                    contract: CatchContractConstraints
                        .updateUserProfilePatchPrefsMessages,
                    onChanged: busy ? null : onMessages,
                  ),
                ),
                onTap: null,
              ),
            ],
          ),
        if (organizers.isNotEmpty)
          CatchSection(
            container: CatchSectionVariant.menu,
            title: l10n.hostOrganizerSettingsOrganizersTitle,
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('settings-row-organizers'),
                title: l10n.hostOrganizerSwitch,
                subtitle: l10n.hostOrganizerSettingsSwitchNote,
                end: CatchRowEnd.value('${organizers.length}'),
                onTap: busy
                    ? null
                    : () => onAction(OrganizerSettingsAction.switchOrganizer),
              ),
            ],
          ),
        CatchSection(
          container: CatchSectionVariant.menu,
          title: l10n.hostOrganizerSettingsAccountTitle,
          children: [
            // The Organizer tab has its own Help row; without an organizer
            // this is the only way to the guides, terms and privacy.
            if (organizers.isEmpty)
              CatchIndexRow(
                key: const ValueKey<String>('settings-row-help'),
                title: l10n.hostOrganizerRowHelp,
                subtitle: l10n.hostOrganizerTabHelpNote,
                end: const CatchRowEnd.opens(),
                onTap: busy
                    ? null
                    : () => onAction(OrganizerSettingsAction.help),
              ),
            SettingsUsageSharingRow(
              value: state.sharesUsage,
              onChanged: busy ? null : onUsageSharing,
            ),
            CatchIndexRow(
              key: const ValueKey<String>('settings-row-delete'),
              title: l10n.hostOrganizerSettingsDelete,
              icon: CatchIcons.delete,
              iconTone: CatchIndexRowTone.danger,
              onTap: busy
                  ? null
                  : () => onAction(OrganizerSettingsAction.deleteAccount),
              end: const CatchRowEnd.opens(),
            ),
          ],
        ),
        CatchButton(
          key: const ValueKey<String>('settings-sign-out'),
          label: l10n.hostOrganizerSettingsSignOut,
          // The drawing signs out from a white outlined button in red text,
          // not a filled destructive one.
          variant: CatchButtonVariant.secondary,
          foregroundColor: CatchTokens.of(context).danger,
          fullWidth: true,
          onPressed: busy
              ? null
              : () => onAction(OrganizerSettingsAction.signOut),
        ),
      ],
    );
  }
}
