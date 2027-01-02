import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The longest invite link name the server takes.
const int hostEventInviteLabelLimit = 80;

enum _ShareField { invite }

/// Sharing a saved event: its link with Copy and Share and, for an
/// invite-only night, named invite links, one per place the host shares it,
/// each counting who opened and booked through it, with Copy and Turn off,
/// and a field to name a new one.
///
/// [link] is null while an invite-only night's private link is still read.
class HostEventShareBody extends StatelessWidget {
  const HostEventShareBody({
    super.key,
    required this.link,
    required this.inviteOnly,
    required this.onCopy,
    required this.onShare,
    this.onPoster,
    this.linkError,
    this.codeMissing = false,
    this.inviteLinks,
    this.inviteLinksError,
    this.onRetry,
    this.newLabel = '',
    this.onNewLabel,
    this.onCreate,
    this.onCopyInvite,
    this.onTurnOff,
    this.pending = false,
    this.workingLinkId,
    this.creating = false,
    this.shareError,
    this.inviteError,
    this.createError,
  });

  final String? link;

  /// Why the private link could not be read; [link] is null then.
  final Object? linkError;

  /// The event has no invite code, so there is no private link to make.
  final bool codeMissing;

  /// The night is invite-only: the link is its private link, and named
  /// invite links show.
  final bool inviteOnly;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  /// Opens a poster whose QR opens the link, for walk-ins at the door; null
  /// when they can't book with it.
  final VoidCallback? onPoster;

  /// Named invite links, newest first; null while they are read.
  final List<EventInviteLink>? inviteLinks;

  /// Why the named links could not be read; [inviteLinks] is null then.
  final Object? inviteLinksError;

  /// Reads the private link and the named links again.
  final VoidCallback? onRetry;
  final String newLabel;

  final ValueChanged<String>? onNewLabel;
  final VoidCallback? onCreate;
  final ValueChanged<EventInviteLink>? onCopyInvite;
  final ValueChanged<EventInviteLink>? onTurnOff;

  /// An invite link command is on its way.
  final bool pending;

  /// The named link whose Copy or Turn off it is.
  final String? workingLinkId;

  /// The new link is being made.
  final bool creating;

  /// Why the last command did not go through, each over what was pressed: Copy
  /// or Share, the named link whose Copy or Turn off it was, and making a new
  /// one.
  final Object? shareError;
  final ({String linkId, Object error})? inviteError;
  final Object? createError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = this.link;
    final inviteLinks = this.inviteLinks;
    return CatchPageBody.sections([
      CatchSection(
        footer: CatchStack(
          children: [
            CatchText(
              inviteOnly
                  ? l10n.hostEventsShareInviteLinkNote
                  : l10n.hostEventsShareLinkNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (link != null)
              CatchButton(
                key: const ValueKey<String>('host-event-share-share'),
                label: l10n.hostEventsShareShare,
                leading: CatchIcon(CatchIcons.share),
                fullWidth: true,
                onPressed: onShare,
              ),
          ],
        ),
        children: [
          if (shareError case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          if (link == null && linkError != null)
            CatchLocalizedErrorBanner(
              linkError!,
              key: const ValueKey<String>('host-event-share-link-error'),
              context: AppErrorContext.event,
              onRetry: onRetry,
            )
          else
            CatchFactRow(
              key: const ValueKey<String>('host-event-share-link'),
              label: inviteOnly
                  ? l10n.hostEventsShareInviteLinkTitle
                  : l10n.hostEventsShareLinkTitle,
              value: codeMissing ? l10n.hostEventsShareCodeMissing : link,
              action: link == null
                  ? null
                  : CatchRowEndAction(
                      key: const ValueKey<String>('host-event-share-copy'),
                      label: l10n.hostEventsShareCopyShort,
                      onPressed: onCopy,
                    ),
            ),
        ],
      ),
      if (onPoster case final onPoster?)
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-event-share-poster'),
              title: l10n.hostCreateQrTitle,
              support: l10n.hostCreateQrNote,
              onTap: onPoster,
            ),
          ],
        ),
      if (inviteOnly)
        CatchSection(
          title: l10n.hostEventsShareNamedTitle,
          footer: CatchText(
            l10n.hostEventsShareNamedNote,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          empty: inviteLinks == null ? null : l10n.hostEventsShareNamedEmpty,
          more: inviteLinks == null && inviteLinksError == null
              ? CatchSectionMore(
                  label: l10n.hostEventsStillLoading,
                  status: CatchButtonStatus.loading,
                  onPressed: () {},
                )
              : null,
          children: [
            if (inviteLinks == null && inviteLinksError != null)
              CatchLocalizedErrorBanner(
                inviteLinksError!,
                key: const ValueKey<String>('host-event-invite-links-error'),
                context: AppErrorContext.event,
                onRetry: onRetry,
              )
            else
              for (final invite
                  in inviteLinks ?? const <EventInviteLink>[]) ...[
                if (inviteError case (
                  :final linkId,
                  :final error,
                ) when linkId == invite.id)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                HostEventInviteLinkRow(
                  key: ValueKey<String>('host-event-invite-${invite.id}'),
                  invite: invite,
                  pending: pending,
                  busy: workingLinkId == invite.id,
                  onCopy: onCopyInvite,
                  onTurnOff: onTurnOff,
                ),
              ],
          ],
        ),
      if (inviteOnly)
        CatchFormScope(
          limits: const {
            _ShareField.invite: CatchFieldLimits(
              maxLength: hostEventInviteLabelLimit,
            ),
          },
          child: CatchSection(
            footer: CatchStack(
              children: [
                if (createError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                CatchButton(
                  key: const ValueKey<String>('host-event-invite-create'),
                  label: l10n.hostEventsShareCreate,
                  variant: CatchButtonVariant.secondary,
                  status: creating
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  leading: CatchIcon(CatchIcons.add),
                  fullWidth: true,
                  onPressed: newLabel.trim().isEmpty || onCreate == null
                      ? null
                      : () {
                          if (!pending) onCreate!();
                        },
                ),
              ],
            ),
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-event-invite-new-label'),
                // No contract: a name for the host's own link, which the
                // create command checks.
                field: _ShareField.invite,
                label: l10n.hostEventsShareNewLabel,
                example: l10n.hostEventsShareNewPlaceholder,
                value: newLabel,
                onChanged: onNewLabel,
              ),
            ],
          ),
        ),
    ]);
  }
}

/// One named invite link: its name and how many opened and booked through it,
/// or that it is turned off. While it works it opens Copy and Turn off.
class HostEventInviteLinkRow extends StatelessWidget {
  const HostEventInviteLinkRow({
    super.key,
    required this.invite,
    required this.pending,
    this.busy = false,
    this.onCopy,
    this.onTurnOff,
  });

  final EventInviteLink invite;

  /// An invite link command is on its way; a tap waits for it.
  final bool pending;

  /// The command is one of this link's own.
  final bool busy;
  final ValueChanged<EventInviteLink>? onCopy;
  final ValueChanged<EventInviteLink>? onTurnOff;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final counts = l10n.hostEventsShareNamedCounts(
      opened: invite.openCount,
      booked: invite.confirmedCount,
    );
    if (invite.isDisabled) {
      return CatchFactRow(
        label: invite.label,
        value: l10n.hostEventsShareNamedOff,
      );
    }
    return CatchLinkRow(
      title: invite.label,
      support: counts,
      busy: busy,
      onTap: () async {
        if (pending) return;
        final command = await showCatchBottomSheet<HostInviteLinkCommand>(
          context: context,
          builder: (context) => CatchSheet.sections(
            const [],
            title: invite.label,
            subtitle: counts,
            primary: CatchDockAction(
              key: const ValueKey<String>('host-event-invite-copy'),
              label: l10n.hostEventsShareCopyLink,
              onPressed: onCopy == null
                  ? null
                  : () => Navigator.of(context).pop(HostInviteLinkCommand.copy),
            ),
            secondary: CatchDockAction(
              key: const ValueKey<String>('host-event-invite-off'),
              label: l10n.hostEventsShareTurnOff,
              destructive: true,
              onPressed: onTurnOff == null
                  ? null
                  : () => Navigator.of(
                      context,
                    ).pop(HostInviteLinkCommand.turnOff),
            ),
          ),
        );
        switch (command) {
          case HostInviteLinkCommand.copy:
            onCopy?.call(invite);
          case HostInviteLinkCommand.turnOff:
            onTurnOff?.call(invite);
          case null:
        }
      },
    );
  }
}

/// What a host can do with a named invite link.
enum HostInviteLinkCommand { copy, turnOff }
