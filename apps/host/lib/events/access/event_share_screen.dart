import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_host_app/events/access/door_poster_sheet.dart';
import 'package:catch_host_app/events/access/event_share_body.dart';
import 'package:catch_host_app/events/access/host_event_private_access_section.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/events/widgets/host_awaited_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Share and invite links for a saved event: its link to copy or share
/// and, for an invite-only night, its private link and named invite links.
///
/// Copy and Share use the clipboard and the share sheet; an invite-only
/// night shares its private link with the existing invite text. Named
/// links are the existing commands (`createEventInviteLink`, the link
/// token read, `disableEventInviteLink`) through
/// [hostEventManageActionsProvider]; a new link is copied as it is made.
class HostEventShareScreen extends ConsumerStatefulWidget {
  const HostEventShareScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  ConsumerState<HostEventShareScreen> createState() =>
      _HostEventShareScreenState();
}

class _HostEventShareScreenState extends ConsumerState<HostEventShareScreen> {
  String _newLabel = '';

  /// Why the last Copy or Turn off of a named link failed, by its id. The links
  /// have nothing to do with each other, so none waits for another.
  final _inviteErrors = <String, Object>{};

  /// The named links whose Copy or Turn off is on its way.
  final _workingLinkIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final request = widget.request;
    final read = ref.watch(watchEventProvider(request.eventId));
    final event = catchAsyncStateFromAsyncValue(read).value;
    final inviteOnly = event?.effectiveEventPolicy.usesInviteOnly ?? false;
    final access = inviteOnly
        ? catchAsyncStateFromAsyncValue(
            ref.watch(watchEventPrivateAccessProvider(request.eventId)),
          )
        : null;
    final inviteCode = access?.value?.inviteCode;
    final linksRead = inviteOnly
        ? catchAsyncStateFromAsyncValue(
            ref.watch(watchEventInviteLinksProvider(request.eventId)),
          )
        : null;
    final inviteLinks = linksRead?.value;
    final shareError =
        failedMutationError(
          ref.watch(HostEventManageController.shareLinkMutation),
        ) ??
        failedMutationError(
          ref.watch(HostEventManageController.sharePrivateLinkMutation),
        );
    final link = event == null
        ? null
        : inviteOnly
        ? hostEventInviteUrl(eventId: request.eventId, inviteCode: inviteCode)
        : AppDeepLinks.event(eventId: request.eventId).toString();
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-share-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          kicker: event?.title,
          title: l10n.hostEventsLinkShare,
        ),
        dock: event == null || link == null
            ? null
            : CatchDock(
                header: shareError == null
                    ? null
                    : CatchLocalizedErrorBanner(
                        shareError,
                        context: AppErrorContext.event,
                      ),
                primary: CatchDockAction(
                  key: const ValueKey<String>('host-event-share-share'),
                  label: l10n.hostEventsShareShare,
                  icon: CatchIcons.share,
                  onPressed: () => unawaited(_share(event, link)),
                ),
              ),
        body: event == null
            ? HostAwaitedBody(
                error: read.error,
                missing: catchAsyncStateFromAsyncValue(read).hasData,
                onRetry: () =>
                    ref.invalidate(watchEventProvider(request.eventId)),
                failed: l10n.hostEventsWorkspaceErrorTitle,
                gone: l10n.hostEventsMissingTitle,
              )
            : HostEventShareBody(
                link: link,
                linkError: access?.error,
                codeMissing: (access?.isSettledData ?? false) && link == null,
                inviteOnly: inviteOnly,
                copyError: failedMutationError(
                  ref.watch(HostEventManageController.copyLinkMutation),
                ),
                inviteErrors: _inviteErrors,
                createError: failedMutationError(
                  ref.watch(HostEventManageController.createInviteLinkMutation),
                ),
                // An invite-only event's link is not for everyone at the door,
                // and one run elsewhere has its own QR.
                onPoster:
                    inviteOnly || event.isExternalCompanion || link == null
                    ? null
                    : () => unawaited(
                        showHostBookingPoster(
                          context,
                          eventName: event.name,
                          link: Uri.parse(link),
                          share: ref.read(externalShareControllerProvider),
                        ),
                      ),
                onCopy: () => unawaited(_copy(link)),
                inviteLinks: inviteLinks == null
                    ? null
                    : ([...inviteLinks]
                        ..sort((a, b) => b.createdAt.compareTo(a.createdAt))),
                inviteLinksError: linksRead?.error,
                onRetry: () {
                  ref
                    ..invalidate(
                      watchEventPrivateAccessProvider(request.eventId),
                    )
                    ..invalidate(
                      watchEventInviteLinksProvider(request.eventId),
                    );
                },
                newLabel: _newLabel,
                creating: ref
                    .watch(HostEventManageController.createInviteLinkMutation)
                    .isPending,
                onNewLabel: (value) => setState(() => _newLabel = value),
                workingLinkIds: _workingLinkIds,
                onCreate: inviteCode == null
                    ? null
                    : () => unawaited(_create(event, inviteCode)),
                onCopyInvite: inviteCode == null
                    ? null
                    : (invite) =>
                          unawaited(_copyInvite(event, inviteCode, invite)),
                onTurnOff: (invite) => unawaited(_turnOff(event, invite)),
              ),
      ),
    );
  }

  Future<void> _copy(String? link) async {
    if (link == null) return;
    _forgetFailures();
    final copied = context.l10n.hostEventsShareCopied;
    try {
      await HostEventManageController.copyLinkMutation.run(
        ref,
        (tx) => tx.get(clipboardControllerProvider).copyText(link),
      );
    } on Object {
      // The body says why, over the button.
      return;
    }
    if (mounted) showCatchNotice(context, copied);
  }

  Future<void> _share(Event event, String? link) async {
    if (link == null) return;
    _forgetFailures();
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    if (!event.effectiveEventPolicy.usesInviteOnly) {
      await _quietly(
        HostEventManageController.shareLinkMutation.run(
          ref,
          (tx) => tx
              .get(externalShareControllerProvider)
              .shareText(text: link, origin: origin),
        ),
      );
      return;
    }
    await _quietly(
      HostEventManageController.sharePrivateLinkMutation.run(ref, (tx) async {
        // Nothing on this screen reads the organizer, so wait for it: a tap
        // must share or say why it could not.
        final organizer = await tx.get(
          watchOrganizerProvider(widget.request.organizerId).future,
        );
        if (organizer == null) {
          throw const DocumentNotFoundException('this organizer');
        }
        return tx
            .get(hostEventManageActionsProvider)
            .sharePrivateLink(
              organizer: organizer,
              event: event,
              inviteLink: link,
              l10n: l10n,
              origin: origin,
            );
      }),
    );
  }

  Future<void> _create(Event event, String inviteCode) async {
    final label = _newLabel.trim();
    if (label.isEmpty) return;
    _forgetFailures();
    final l10n = context.l10n;
    final String made;
    try {
      made = await HostEventManageController.createInviteLinkMutation.run(
        ref,
        (tx) => tx
            .get(hostEventManageActionsProvider)
            .createInviteLink(
              event: event,
              inviteCode: inviteCode,
              draft: HostInviteLinkDraft(label: label),
            ),
      );
    } on Object {
      // The body says why, over the button.
      return;
    }
    if (!mounted) return;
    // A name typed for the next one meanwhile stays.
    if (_newLabel.trim() == label) setState(() => _newLabel = '');
    showCatchNotice(context, l10n.hostEventsShareCopiedNamed(label: made));
  }

  Future<void> _copyInvite(
    Event event,
    String inviteCode,
    EventInviteLink invite,
  ) async {
    final l10n = context.l10n;
    _forgetFailures();
    setState(() => _workingLinkIds.add(invite.id));
    final String label;
    try {
      label = await HostEventManageController.copyInviteLinkMutation(invite.id)
          .run(
            ref,
            (tx) => tx
                .get(hostEventManageActionsProvider)
                .copyInviteLink(
                  event: event,
                  inviteCode: inviteCode,
                  link: invite,
                ),
          );
    } on Object catch (error) {
      _inviteFailed(invite, error);
      return;
    } finally {
      if (mounted) setState(() => _workingLinkIds.remove(invite.id));
    }
    if (mounted) {
      showCatchNotice(context, l10n.hostEventsShareCopiedNamed(label: label));
    }
  }

  Future<void> _turnOff(Event event, EventInviteLink invite) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostEventsShareTurnOffTitle(label: invite.label),
      message: l10n.hostEventsShareTurnOffBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostEventsShareKeepOn,
          value: false,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostEventsShareTurnOff,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    final turningOff = HostEventManageController.disableInviteLinkMutation(
      invite.id,
    );
    // Asked for twice, it is turned off once.
    if (ref.read(turningOff).isPending) return;
    _forgetFailures();
    setState(() => _workingLinkIds.add(invite.id));
    try {
      await turningOff.run(
        ref,
        (tx) => tx
            .get(hostEventManageActionsProvider)
            .disableInviteLink(event: event, link: invite),
      );
    } on Object catch (error) {
      _inviteFailed(invite, error);
    } finally {
      if (mounted) setState(() => _workingLinkIds.remove(invite.id));
    }
  }

  /// The next thing starts, so nothing says any more that an earlier one went
  /// wrong.
  void _forgetFailures() {
    setState(_inviteErrors.clear);
    for (final mutation in <Mutation<Object?>>[
      HostEventManageController.createInviteLinkMutation,
      HostEventManageController.copyLinkMutation,
      HostEventManageController.sharePrivateLinkMutation,
      HostEventManageController.shareLinkMutation,
    ]) {
      if (ref.read(mutation).hasError) mutation.reset(ref);
    }
  }

  void _inviteFailed(EventInviteLink invite, Object error) {
    if (mounted) setState(() => _inviteErrors[invite.id] = writeFailure(error));
  }

  Future<void> _quietly(Future<Object?> command) =>
      command.then<void>((_) {}, onError: (Object _) {});
}
