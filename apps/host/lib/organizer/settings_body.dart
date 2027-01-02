import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    VoidCallback open(OrganizerSettingsAction action) =>
        () => onAction(action);
    return AbsorbPointer(
      absorbing: state.running != null,
      child: CatchSettingsBody(
        header: switch (state.accountError) {
          null => null,
          final error => CatchLocalizedErrorBanner(
            error,
            key: const ValueKey<String>('settings-account-error'),
            context: AppErrorContext.profile,
            onRetry: onRetry,
          ),
        },
        groups: [
          CatchSettingsGroup(
            title: l10n.hostOrganizerSettingsProfileTitle,
            rows: [
              CatchLinkRow(
                key: const ValueKey<String>('settings-row-name'),
                title: l10n.hostOrganizerSettingsNameAndBio,
                value: state.name,
                onTap: state.profileRead
                    ? open(OrganizerSettingsAction.editName)
                    : null,
              ),
              if (state.hasProfile)
                CatchLinkRow(
                  key: const ValueKey<String>('settings-row-profile-preview'),
                  title: l10n.hostOrganizerSettingsSeeProfile,
                  support: l10n.hostOrganizerSettingsSeeProfileNote,
                  onTap: open(OrganizerSettingsAction.previewProfile),
                ),
              if (state.phone case final phone?)
                CatchFactRow(
                  label: l10n.hostOrganizerSettingsPhone,
                  value: phone,
                ),
            ],
          ),
          CatchSettingsGroup(
            title: l10n.hostOrganizerSettingsNotifyTitle,
            rows: [
              if (messagesOn != null) ...[
                if (state.failed[OrganizerSettingsAction.messages]
                    case final words?)
                  CatchNotice.inline(tone: CatchNoticeTone.danger, body: words),
                CatchSettingRow(
                  key: const ValueKey<String>('settings-notify-messages'),
                  title: l10n.hostOrganizerSettingsNotifyMessages,
                  support: l10n.hostOrganizerSettingsNotifyKicker,
                  value: messagesOn,
                  onChanged: onMessages,
                ),
              ],
            ],
          ),
          CatchSettingsGroup(
            title: l10n.hostOrganizerSettingsOrganizersTitle,
            rows: [
              if (organizers.isNotEmpty)
                CatchLinkRow(
                  key: const ValueKey<String>('settings-row-organizers'),
                  title: l10n.hostOrganizerSwitch,
                  support: l10n.hostOrganizerSettingsSwitchNote,
                  value: '${organizers.length}',
                  onTap: open(OrganizerSettingsAction.switchOrganizer),
                ),
              if (state.ownedOrganizerName case final organizer?) ...[
                if (state.failed[OrganizerSettingsAction.closeOrganizer]
                    case final words?)
                  CatchNotice.inline(tone: CatchNoticeTone.danger, body: words),
                CatchLinkRow(
                  key: const ValueKey<String>('settings-row-close-organizer'),
                  title: l10n.hostOrganizerCloseRow(organizer: organizer),
                  destructive: true,
                  busy: state.running == OrganizerSettingsAction.closeOrganizer,
                  onTap: open(OrganizerSettingsAction.closeOrganizer),
                ),
              ],
            ],
          ),
          CatchSettingsGroup(
            title: l10n.hostOrganizerSettingsAccountTitle,
            rows: [
              // The Organizer tab has its own Help row; without an organizer
              // this is the only way to the guides, terms and privacy.
              if (organizers.isEmpty)
                CatchLinkRow(
                  key: const ValueKey<String>('settings-row-help'),
                  title: l10n.hostOrganizerRowHelp,
                  support: l10n.hostOrganizerTabHelpNote,
                  onTap: open(OrganizerSettingsAction.help),
                ),
              // Off until the host turns it on.
              if (state.failed[OrganizerSettingsAction.shareUsage]
                  case final words?)
                CatchNotice.inline(tone: CatchNoticeTone.danger, body: words),
              CatchSettingRow(
                key: const ValueKey<String>('settings-share-usage'),
                title: l10n.hostAnalyticsPrivacyTitle,
                value: state.sharesUsage,
                onChanged: onUsageSharing,
              ),
              if (state.failed[OrganizerSettingsAction.deleteAccount]
                  case final words?)
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: words,
                  actions: [
                    // Starts over with the check, and asks again before
                    // anything goes.
                    CatchNoticeAction.reload(
                      label: l10n.sharedActionTryAgain,
                      onPressed: open(OrganizerSettingsAction.deleteAccount),
                    ),
                  ],
                ),
              CatchLinkRow(
                key: const ValueKey<String>('settings-row-delete'),
                title: l10n.hostOrganizerSettingsDelete,
                destructive: true,
                busy: state.running == OrganizerSettingsAction.deleteAccount,
                onTap: open(OrganizerSettingsAction.deleteAccount),
              ),
            ],
          ),
        ],
        leave: CatchSettingsLeave(
          buttonKey: const ValueKey<String>('settings-sign-out'),
          label: l10n.hostOrganizerSettingsSignOut,
          onPressed: open(OrganizerSettingsAction.signOut),
          busy: state.running == OrganizerSettingsAction.signOut,
          error: state.failed[OrganizerSettingsAction.signOut],
        ),
      ),
    );
  }
}
