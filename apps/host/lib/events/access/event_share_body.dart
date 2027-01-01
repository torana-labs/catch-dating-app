import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The longest invite link name the server takes.
const int hostEventInviteLabelLimit = 80;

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
    this.linkError,
    this.codeMissing = false,
    this.inviteLinks,
    this.inviteLinksError,
    this.onRetry,
    this.newLabel = '',
    this.labelController,
    this.onNewLabel,
    this.onCreate,
    this.onCopyInvite,
    this.onTurnOff,
    this.pending = false,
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

  /// Named invite links, newest first; null while they are read.
  final List<EventInviteLink>? inviteLinks;

  /// Why the named links could not be read; [inviteLinks] is null then.
  final Object? inviteLinksError;

  /// Reads the private link and the named links again.
  final VoidCallback? onRetry;
  final String newLabel;

  /// The new link's name field, which the screen clears after a create.
  final TextEditingController? labelController;
  final ValueChanged<String>? onNewLabel;
  final VoidCallback? onCreate;
  final ValueChanged<EventInviteLink>? onCopyInvite;
  final ValueChanged<EventInviteLink>? onTurnOff;

  /// An invite link command is on its way.
  final bool pending;

  /// Why the last command did not go through, each where it was pressed: Copy
  /// or Share, under the named link whose Copy or
  /// Turn off it was, and making a new one.
  final Object? shareError;
  final ({String linkId, Object error})? inviteError;
  final Object? createError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = this.link;
    final inviteLinks = this.inviteLinks;
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(
            title: inviteOnly
                ? l10n.hostEventsShareInviteLinkTitle
                : l10n.hostEventsShareLinkTitle,
            kicker: inviteOnly
                ? l10n.hostEventsShareInviteLinkNote
                : l10n.hostEventsShareLinkNote,
            children: [
              if (link == null && linkError != null)
                CatchLocalizedErrorBanner(
                  linkError!,
                  key: const ValueKey<String>('host-event-share-link-error'),
                  context: AppErrorContext.event,
                  onRetry: onRetry,
                )
              else if (codeMissing)
                CatchText(
                  l10n.hostEventsShareCodeMissing,
                  key: const ValueKey<String>('host-event-share-code-missing'),
                  tone: CatchTextTone.secondary,
                )
              else if (link == null)
                const CatchLoadingIndicator()
              else
                CatchStack(
                  children: [
                    CatchText(
                      link,
                      key: const ValueKey<String>('host-event-share-link'),
                      tone: CatchTextTone.secondary,
                      maxLines: 2,
                    ),
                    if (shareError case final error?)
                      CatchLocalizedErrorBanner(
                        error,
                        context: AppErrorContext.event,
                      ),
                    CatchStack(
                      direction: CatchStackDirection.row,
                      gap: CatchStackGap.g8,
                      children: [
                        Expanded(
                          child: CatchButton(
                            key: const ValueKey<String>(
                              'host-event-share-copy',
                            ),
                            label: l10n.hostEventsShareCopy,
                            leading: CatchIcon(CatchIcons.copy),
                            fullWidth: true,
                            onPressed: onCopy,
                          ),
                        ),
                        Expanded(
                          child: CatchButton(
                            key: const ValueKey<String>(
                              'host-event-share-share',
                            ),
                            label: l10n.hostEventsShareShare,
                            variant: CatchButtonVariant.secondary,
                            leading: CatchIcon(CatchIcons.share),
                            fullWidth: true,
                            onPressed: onShare,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
          if (inviteOnly)
            CatchSection(
              title: l10n.hostEventsShareNamedTitle,
              kicker: l10n.hostEventsShareNamedNote,
              empty: inviteLinks == null
                  ? null
                  : l10n.hostEventsShareNamedEmpty,
              children: [
                if (inviteLinks == null && inviteLinksError != null)
                  CatchLocalizedErrorBanner(
                    inviteLinksError!,
                    key: const ValueKey<String>(
                      'host-event-invite-links-error',
                    ),
                    context: AppErrorContext.event,
                    onRetry: onRetry,
                  )
                else if (inviteLinks == null)
                  const CatchLoadingIndicator()
                else
                  for (final invite in inviteLinks)
                    CatchStack(
                      key: ValueKey<String>(
                        'host-event-invite-item-${invite.id}',
                      ),
                      children: [
                        HostEventInviteLinkRow(
                          key: ValueKey<String>(
                            'host-event-invite-${invite.id}',
                          ),
                          invite: invite,
                          pending: pending,
                          onCopy: onCopyInvite,
                          onTurnOff: onTurnOff,
                        ),
                        if (inviteError case (
                          :final linkId,
                          :final error,
                        ) when linkId == invite.id)
                          CatchLocalizedErrorBanner(
                            error,
                            context: AppErrorContext.event,
                          ),
                      ],
                    ),
              ],
            ),
          if (inviteOnly)
            // One stack, not a list of rows: no line between the name and the
            // button that makes the link. The field is a lane of its own.
            CatchStack(
              children: [
                CatchFieldLanes.single(
                  child: CatchField.input(
                    key: const ValueKey<String>('host-event-invite-new-label'),
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostEventsShareNewLabel,
                    placeholder: l10n.hostEventsShareNewPlaceholder,
                    maxLength: hostEventInviteLabelLimit,
                    controller: labelController,
                    contractExemption:
                        'A name the host gives an invite link; the create '
                        'command validates it and stores no contact detail.',
                    onChanged: onNewLabel,
                  ),
                ),
                if (createError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                CatchButton(
                  key: const ValueKey<String>('host-event-invite-create'),
                  label: l10n.hostEventsShareCreate,
                  variant: CatchButtonVariant.secondary,
                  leading: CatchIcon(CatchIcons.add),
                  fullWidth: true,
                  onPressed: pending || newLabel.trim().isEmpty
                      ? null
                      : onCreate,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// One named invite link: its name and how many opened and booked through it
/// (or that it is turned off). While it works the row ends in Copy, with Turn
/// off as quiet text under the counts.
class HostEventInviteLinkRow extends StatelessWidget {
  const HostEventInviteLinkRow({
    super.key,
    required this.invite,
    required this.pending,
    this.onCopy,
    this.onTurnOff,
  });

  final EventInviteLink invite;
  final bool pending;
  final ValueChanged<EventInviteLink>? onCopy;
  final ValueChanged<EventInviteLink>? onTurnOff;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final off = invite.isDisabled;
    return CatchIndexRow(
      title: invite.label,
      subtitle: off
          ? l10n.hostEventsShareNamedOff
          : l10n.hostEventsShareNamedCounts(
              opened: invite.openCount,
              booked: invite.confirmedCount,
            ),
      onTap: null,
      density: CatchIndexRowSize.roomy,
      end: off
          ? const CatchRowEnd.none()
          : CatchRowEnd.action(
              key: ValueKey<String>('host-event-invite-copy-${invite.id}'),
              label: l10n.hostEventsShareCopyShort,
              onPressed: pending || onCopy == null
                  ? null
                  : () => onCopy!(invite),
            ),
      footer: off
          ? null
          : CatchButton.text(
              key: ValueKey<String>('host-event-invite-off-${invite.id}'),
              label: l10n.hostEventsShareTurnOff,
              tone: CatchButtonTone.neutral,
              padding: CatchInsets.startTextAction,
              alignment: AlignmentDirectional.centerStart,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onPressed: pending || onTurnOff == null
                  ? null
                  : () => onTurnOff!(invite),
            ),
    );
  }
}
