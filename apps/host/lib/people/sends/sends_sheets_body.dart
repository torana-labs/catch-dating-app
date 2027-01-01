import 'dart:async';

import 'package:catch_audience/domain/crm/host_communication_plan.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/follower_update_allowance.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One personal WhatsApp handoff: where it is and what Catch can and cannot
/// prove, and the next step: Open WhatsApp (the stored number is checked
/// again first), then Mark as sent, each with Skip beside it. Pops true when the handoff
/// changed. The commands come from Sends.
class HostManualSendSheet extends StatefulWidget {
  const HostManualSendSheet({
    super.key,
    required this.task,
    required this.onOpenWhatsapp,
    required this.onMark,
  });

  final HostManualSendTask task;

  /// Checks the number, opens WhatsApp and records it; resolves the task
  /// as it now stands. [stillOpen] says whether the sheet is still showing
  /// once the number is checked: WhatsApp opens only if it is.
  final Future<HostManualSendTask> Function(
    HostManualSendTask task, {
    required bool Function() stillOpen,
  })
  onOpenWhatsapp;

  /// Records the host's mark (sent or skipped).
  final Future<void> Function(
    HostManualSendTask task,
    HostManualSendTaskAction action,
  )
  onMark;

  @override
  State<HostManualSendSheet> createState() => _HostManualSendSheetState();
}

class _HostManualSendSheetState extends State<HostManualSendSheet> {
  late HostManualSendTask _task = widget.task;
  _HandoffStep? _running;

  bool get _busy => _running != null;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final opened = _task.status == HostManualSendTaskStatus.handoffOpened;
    final waiting = _task.status == HostManualSendTaskStatus.queued;
    return CatchSheet.sections(
      [
        CatchNotice.inline(
          title: hostManualTaskStatus(l10n, _task),
          body: l10n.hostManualSendTaskDisclosure,
        ),
        CatchSection(
          footer: opened || waiting
              ? CatchText(
                  l10n.hostManualSendTaskSkipBody,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                )
              : null,
          children: [
            if (opened)
              CatchLinkRow(
                key: const ValueKey<String>('host-manual-send-open-again'),
                title: l10n.hostManualSendTaskOpenAgain,
                support: phoneForReading(_task.phoneE164),
                busy: _running == _HandoffStep.open,
                onTap: () => unawaited(_openWhatsapp()),
              )
            else
              CatchFactRow(
                label: l10n.hostCustomersPhone,
                value: phoneForReading(_task.phoneE164),
              ),
          ],
        ),
      ],
      title: l10n.hostManualSendTaskTitle(name: _task.displayName),
      subtitle: l10n.hostManualSendTaskSubtitle,
      primary: opened
          ? CatchDockAction(
              key: const ValueKey<String>('host-manual-send-mark-sent'),
              label: l10n.hostManualSendTaskMarkSent,
              loading: _running == _HandoffStep.sent,
              onPressed: () =>
                  unawaited(_mark(HostManualSendTaskAction.hostMarkedSent)),
            )
          : waiting
          ? CatchDockAction(
              key: const ValueKey<String>('host-manual-send-open-whatsapp'),
              label: l10n.hostManualSendTaskOpenWhatsapp,
              loading: _running == _HandoffStep.open,
              onPressed: () => unawaited(_openWhatsapp()),
            )
          : null,
      secondary: opened || waiting
          ? CatchDockAction(
              key: const ValueKey<String>('host-manual-send-skip'),
              label: l10n.hostManualSendTaskSkip,
              loading: _running == _HandoffStep.skip,
              onPressed: () =>
                  unawaited(_mark(HostManualSendTaskAction.skipped)),
            )
          : null,
    );
  }

  Future<void> _openWhatsapp() async {
    if (_busy) return;
    setState(() => _running = _HandoffStep.open);
    try {
      // provider-graph: ownership-widget-async-callback:_HostManualSendSheetState._openWhatsapp:await:widget.onOpenWhatsapp watch CAT156 -- Sends owns the commands (check the number, open WhatsApp, record it); the sheet holds only its busy flag and the task it shows.
      final updated = await widget.onOpenWhatsapp(
        _task,
        stillOpen: () => mounted,
      );
      if (mounted) setState(() => _task = updated);
    } on Object catch (error) {
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.customer,
        );
      }
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  Future<void> _mark(HostManualSendTaskAction action) async {
    if (_busy) return;
    setState(
      () => _running = action == HostManualSendTaskAction.skipped
          ? _HandoffStep.skip
          : _HandoffStep.sent,
    );
    try {
      // provider-graph: ownership-widget-async-callback:_HostManualSendSheetState._mark:await:widget.onMark watch CAT156 -- Sends owns the mark command; the sheet holds only its busy flag and closes once it succeeds.
      await widget.onMark(_task, action);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.customer,
        );
      }
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }
}

/// What the host pressed and waits for.
enum _HandoffStep { open, sent, skip }

/// What Check options found for each handoff (up to 50): a managed route
/// is available, keep it by hand, unavailable, no longer active, or the
/// number changed.
class HostManualSendReplanSheet extends StatelessWidget {
  const HostManualSendReplanSheet({
    super.key,
    required this.tasks,
    required this.results,
  });

  final List<HostManualSendTask> tasks;
  final Map<String, HostManualSendTaskReplanResult> results;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final task in tasks.take(50))
              CatchIndexRow(
                key: ValueKey<String>('host-manual-replan-${task.taskId}'),
                title: task.displayName,
                subtitle: hostManualReplanBody(l10n, results[task.taskId]),
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
          ],
        ),
      ],
      title: l10n.hostManualSendReplanTitle,
      subtitle: l10n.hostManualSendReplanSubtitle,
    );
  }
}

/// A replan result in the host's words.
String hostManualReplanBody(
  AppLocalizations l10n,
  HostManualSendTaskReplanResult? result,
) => result?.blocker == HostCommunicationRouteBlocker.endpointChanged
    ? l10n.hostManualSendReplanEndpointChanged
    : switch (result?.disposition) {
        HostManualSendTaskDisposition.managedRouteAvailable =>
          l10n.hostManualSendReplanManagedAvailable,
        HostManualSendTaskDisposition.keepByHand =>
          l10n.hostManualSendReplanKeepByHand,
        HostManualSendTaskDisposition.unavailable =>
          l10n.hostManualSendReplanUnavailable,
        HostManualSendTaskDisposition.taskInactive =>
          l10n.hostManualSendReplanInactive,
        null => l10n.hostManualSendReplanUnavailable,
      };

/// Posts a follower update; resolves once the callable accepts it, with
/// the WhatsApp messages queued (null when it goes out in the app only).
typedef HostFollowerUpdateSubmit =
    Future<int?> Function({required String requestId, required String text});

/// A follower update: the weekly quota, where it appears, and the update
/// (500 characters). The server decides how it reaches each follower. Pops
/// the post response once the callable accepts it.
class HostFollowerUpdateSheet extends StatefulWidget {
  const HostFollowerUpdateSheet({
    super.key,
    required this.remainingQuota,
    required this.weeklyQuota,
    this.whatsapp,
    this.whatsappStatus = HostSendsReadStatus.ready,
    required this.requestIdFactory,
    required this.onSubmit,
    this.text = '',
    this.onText,
  });

  final int remainingQuota;

  /// Follower updates an organizer may post in seven days.
  final int weeklyQuota;

  /// How many more can also go on WhatsApp; null when none do.
  final FollowerWhatsappAllowance? whatsapp;

  /// Where the read of [whatsapp] is. The update can go out meanwhile.
  final HostSendsReadStatus whatsappStatus;
  final String Function() requestIdFactory;
  final HostFollowerUpdateSubmit onSubmit;

  /// What was typed last time and not posted.
  final String text;
  final ValueChanged<String>? onText;

  @override
  State<HostFollowerUpdateSheet> createState() =>
      _HostFollowerUpdateSheetState();
}

class _HostFollowerUpdateSheetState extends State<HostFollowerUpdateSheet> {
  late final _controller = TextEditingController(text: widget.text);
  Object? _error;
  bool _pending = false;
  late String _requestId;

  @override
  void initState() {
    super.initState();
    _requestId = widget.requestIdFactory();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = _controller.text.trim();
    final canSubmit = !_pending && widget.remainingQuota > 0 && text.isNotEmpty;
    final whatsapp = widget.whatsapp;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostFollowerUpdateInApp,
              value: l10n.hostFollowerUpdateInAppLeft(
                left: widget.remainingQuota,
                limit: widget.weeklyQuota,
              ),
            ),
            if (widget.whatsappStatus != HostSendsReadStatus.ready)
              CatchFactRow(
                label: l10n.hostFollowerUpdateOnWhatsapp,
                value: widget.whatsappStatus == HostSendsReadStatus.loading
                    ? l10n.hostSendsChannelChecking
                    : l10n.hostNewMessageUnavailable,
              )
            else if (whatsapp != null)
              CatchFactRow(
                key: const ValueKey<String>('host-follower-update-whatsapp'),
                label: l10n.hostFollowerUpdateOnWhatsapp,
                value: switch (whatsapp) {
                  FollowerWhatsappAllowance(left: 0, nextAt: final next?) =>
                    l10n.hostFollowerUpdateWhatsappNext(
                      date: AppTimeFormatters.monthDayYear(next),
                    ),
                  _ => l10n.hostFollowerUpdateWhatsappLeft(
                    left: whatsapp.left,
                    limit: whatsapp.limit,
                    days: whatsapp.days,
                  ),
                },
              ),
          ],
        ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-follower-update-text'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostsHostOrganizerToolsTitleUpdate,
            contract:
                CatchContractConstraints.createOrganizerPostCallablePayloadText,
            controller: _controller,
            placeholder: l10n.hostsHostOrganizerToolsPlaceholderShareARouteNote,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 5,
            minLines: 3,
            helperText: l10n
                .hostsHostOrganizerToolsHelpertextValue1CharactersLeft(
                  value1: 500 - _controller.text.length,
                ),
            states: {if (_pending) WidgetState.disabled},
            onChanged: (text) {
              setState(() => _requestId = widget.requestIdFactory());
              widget.onText?.call(text);
            },
          ),
        ),
      ],
      title: l10n.hostsHostOrganizerToolsTitlePostToFollowers,
      subtitle: [
        l10n.hostSendsFollowerUpdateDescription,
        if (whatsapp?.left == 0) l10n.hostFollowerUpdateAppOnly,
      ].join(' '),
      error: _error == null
          ? null
          : l10n.hostsHostOrganizerToolsTextCouldNotPostThis,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-follower-update-submit'),
        label: _pending
            ? l10n.hostsHostOrganizerToolsLabelPosting
            : l10n.hostsHostOrganizerToolsLabelPostUpdate,
        loading: _pending,
        onPressed: _pending || canSubmit
            ? () => unawaited(_submit(text))
            : null,
      ),
    );
  }

  Future<void> _submit(String text) async {
    if (_pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      final queued = await widget.onSubmit(requestId: _requestId, text: text);
      if (mounted) {
        Navigator.of(context).pop(HostFollowerUpdatePosted(queued));
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = error;
      });
    }
  }
}

/// Draws the sheet again with each answer about WhatsApp.
typedef HostFollowerAllowanceWatch =
    Widget Function(
      Widget Function(FollowerWhatsappAllowance?, HostSendsReadStatus) sheet,
    );

/// Opens the follower update sheet and, once the callable accepts the
/// post, confirms it (with the WhatsApp messages queued, if any). Returns
/// true only after the post was accepted; dismissing returns false.
Future<bool> showHostFollowerUpdateSheet({
  required BuildContext context,
  required int remainingQuota,
  required int weeklyQuota,
  HostFollowerAllowanceWatch? watchAllowance,
  required String Function() requestIdFactory,
  required HostFollowerUpdateSubmit onSubmitPost,
  String text = '',
  ValueChanged<String>? onText,
}) async {
  final posted = await showCatchBottomSheet<HostFollowerUpdatePosted>(
    context: context,
    // Watched while the sheet is open: an answer that comes late still shows.
    builder: (_) {
      Widget sheet(
        FollowerWhatsappAllowance? whatsapp,
        HostSendsReadStatus status,
      ) => HostFollowerUpdateSheet(
        remainingQuota: remainingQuota,
        weeklyQuota: weeklyQuota,
        whatsapp: whatsapp,
        whatsappStatus: status,
        text: text,
        onText: onText,
        requestIdFactory: requestIdFactory,
        onSubmit: onSubmitPost,
      );
      return watchAllowance?.call(sheet) ??
          sheet(null, HostSendsReadStatus.ready);
    },
  );
  if (posted != null && context.mounted) {
    final queued = posted.whatsappQueued;
    showCatchNotice(
      context,
      queued == null
          ? context.l10n.hostsHostOrganizerToolsCatchbuttonPostedToFollowers
          : context.l10n.hostFollowerUpdatePostedWhatsapp(count: queued),
    );
  }
  return posted != null;
}

/// What the follower update sheet pops once the callable accepted the post.
final class HostFollowerUpdatePosted {
  const HostFollowerUpdatePosted(this.whatsappQueued);

  /// WhatsApp messages queued; null when it went out in the app only.
  final int? whatsappQueued;
}
