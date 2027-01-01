import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/inbox/program_inbox_body.dart';
import 'package:catch_host_app/programs/planner/inbox/program_saved_reply_commands.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_assistant_views_repository.dart';
import 'package:catch_programmes/data/program_inbox_views_repository.dart';
import 'package:catch_programmes/data/program_snapshot_reader.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// Guest messages (RbProgInbox), from the thread, message and sender read
/// models (`programWhatsappThreadViews`, `programWhatsappMessages`,
/// `programSenderViews`). Send runs `sendProgramWhatsappReply` inside
/// the 24-hour window; Take over and Hand back run
/// `setProgramWhatsappThreadHandling`; saved replies fill the composer.
class HostProgramInboxScreen extends ConsumerStatefulWidget {
  const HostProgramInboxScreen({
    super.key,
    required this.programId,
    this.initialThreadId,
  });

  final String programId;

  /// The conversation that opens beside the list.
  final String? initialThreadId;

  @override
  ConsumerState<HostProgramInboxScreen> createState() =>
      _HostProgramInboxScreenState();
}

class _HostProgramInboxScreenState extends ConsumerState<HostProgramInboxScreen>
    with FormDraftKeeping {
  ProgramWhatsappFilter _filter = ProgramWhatsappFilter.needsYou;
  late String? _threadId = widget.initialThreadId;
  String? _cannedReplyId;

  /// The reply on its way, and whether the conversation is changing hands.
  Future<void>? _reply;
  bool _handing = false;
  String? _handlingError;
  String? _replyError;
  final _composer = TextEditingController();

  @override
  void initState() {
    super.initState();
    _composer.addListener(keepDraft);
  }

  @override
  Map<String, Object?>? get draftValues =>
      _composer.text.trim().isEmpty ? null : {'text': _composer.text};

  @override
  void restoreDraft(Map<String, Object?> values) {
    if (values['text'] case final String text) _composer.text = text;
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  String _key(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-'
      '${_random.nextInt(1 << 30)}';

  /// Reads the inbox and the open conversation again after a failed load.
  /// A command needs no refresh: both are listeners and show its result.
  void _refresh() {
    ref.invalidate(programWhatsappThreadRowsStreamProvider(widget.programId));
    ref.invalidate(programSenderViewStreamProvider(widget.programId));
    final threadId = _threadId;
    if (threadId != null) {
      ref.invalidate(
        programWhatsappThreadStreamProvider(widget.programId, threadId),
      );
    }
  }

  /// Marks the open conversation read once per revision, the write half of
  /// opening it.
  final Map<String, int> _marked = {};

  /// The revision marking a thread read answered, newer than the view's
  /// until the trigger catches up.
  final Map<String, int> _readRevision = {};
  void _markRead(ProgramWhatsappThreadSummary thread) {
    if (thread.unreadCount == 0 ||
        _marked[thread.threadId] == thread.revision) {
      return;
    }
    _marked[thread.threadId] = thread.revision;
    unawaited(
      ref
          .read(programInboxCommandsProvider)
          .markWhatsappThreadRead(
            programId: widget.programId,
            threadId: thread.threadId,
          )
          .then<void>(
            (revision) => _readRevision[thread.threadId] = revision,
            onError: (Object _) {},
          ),
    );
  }

  /// Runs [action] on the open conversation and says whether it failed: on the
  /// conversation, where it stays until the next try, or in a notice once the
  /// planner has opened another one.
  Future<void> _run(
    Future<void> Function() action,
    String failure, {
    bool underTitle = false,
  }) async {
    final threadId = _threadId;
    try {
      // provider-graph: ownership-widget-async-callback:_HostProgramInboxScreenState._run:await:action watch CAT156 -- Each action is a programInboxCommandsProvider command; _run only says what failed. No loaded data, authority or retry identity lives here; it moves to a generated mutation with the inbox's CAT156 migration.
      await action();
    } on Object {
      if (!mounted) return;
      if (_threadId != threadId) {
        showCatchNotice(context, failure, tone: CatchNoticeTone.danger);
        return;
      }
      setState(() {
        if (underTitle) {
          _handlingError = failure;
        } else {
          _replyError = failure;
        }
      });
    }
  }

  void _clearErrors() {
    _handlingError = null;
    _replyError = null;
  }

  /// Sends a reply. The composer clears itself as it hands the text over, so
  /// nothing here clears it once the reply lands: by then the host may have
  /// typed the next message. A failed reply puts its text back, unless the
  /// host has moved on (left, opened another conversation or typed again).
  void _send(ProgramWhatsappThread thread, String text) {
    final body = text.trim();
    if (body.isEmpty) return;
    final threadId = thread.summary.threadId;
    final cannedReplyId = _cannedReplyId;
    _cannedReplyId = null;
    final reply =
        _run(() async {
          try {
            await ref
                .read(programInboxCommandsProvider)
                .sendWhatsappReply(
                  programId: widget.programId,
                  threadId: threadId,
                  text: body,
                  idempotencyKey: _key('reply'),
                  lastInboundAt: thread.summary.lastInboundAt,
                  cannedReplyId: cannedReplyId,
                );
          } on Object {
            if (mounted && _threadId == threadId && _composer.text.isEmpty) {
              _composer.text = body;
              _cannedReplyId = cannedReplyId;
            }
            rethrow;
          }
        }, context.l10n.hostProgramInboxSendFailed).whenComplete(() {
          if (mounted) setState(() => _reply = null);
        });
    setState(() {
      _clearErrors();
      _reply = reply;
    });
  }

  /// A reply on its way finishes first, then the conversation changes hands.
  Future<void> _handling(
    ProgramWhatsappThreadSummary thread,
    ProgramWhatsappHandledBy handledBy,
    ProgramWhatsappThreadState? state,
  ) async {
    if (_handing) return;
    final failure = context.l10n.hostProgramInboxHandlingFailed;
    setState(() {
      _handing = true;
      _clearErrors();
    });
    await _reply;
    if (!mounted) return;
    final newest = ref
        .read(programWhatsappThreadProvider(widget.programId, thread.threadId))
        .value
        ?.value
        .summary
        .revision;
    await _run(
      () => ref
          .read(programInboxCommandsProvider)
          .setWhatsappThreadHandling(
            programId: widget.programId,
            threadId: thread.threadId,
            expectedRevision: [
              thread.revision,
              newest ?? 0,
              _readRevision[thread.threadId] ?? 0,
            ].reduce(max),
            handledBy: handledBy,
            state: state,
          ),
      failure,
      // Marked handled from the notice over the box, so it fails there.
      underTitle: state == null,
    );
    if (mounted) setState(() => _handing = false);
  }

  void _back() => hostWorkspaceBack(context);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programWhatsappInboxProvider(widget.programId, _filter)),
    );
    final inbox = read.value?.value;
    final threadId = _threadId;
    if (threadId != null) {
      watchDraft('wedding-reply/${widget.programId}/$threadId');
      ref.listen(programWhatsappThreadProvider(widget.programId, threadId), (
        _,
        next,
      ) {
        final summary = next.value?.value.summary;
        if (summary != null) _markRead(summary);
      });
    }
    final CatchAsyncState<ProgramReadView<ProgramWhatsappThread>>? threadRead =
        threadId == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(
              programWhatsappThreadProvider(widget.programId, threadId),
            ),
          );
    final thread = threadRead?.value?.value;
    final canned =
        catchAsyncStateFromAsyncValue(
          ref.watch(programCannedRepliesProvider(widget.programId)),
        ).value?.value ??
        const <ProgramCannedReply>[];
    final status = read.hasError
        ? HostProgramStatus.error
        : inbox == null
        ? HostProgramStatus.loading
        : HostProgramStatus.ready;
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen.fixed(
        key: const ValueKey<String>('host-programme-inbox-screen'),
        // Once the inbox is ready its pane header carries the title, back
        // and settings, as on Rooms and the ID tracker; a top bar as well
        // would show "Guest messages" twice. While it loads or fails the
        // body has no header, so the top bar keeps the way back.
        topBar: status == HostProgramStatus.ready
            ? null
            : CatchTopBar(
                variant: CatchTopBarVariant.tool,
                back: CatchTopBarBack(
                  label: l10n.hostProgramBackToProgram,
                  onPressed: _back,
                ),
                title: l10n.hostProgramInboxTitle,
              ),
        body: HostProgramInboxBody(
          status: status,
          inbox: inbox,
          filter: _filter,
          selectedThreadId: threadId,
          thread: thread,
          threadStatus: switch (threadRead?.status) {
            CatchAsyncStatus.data when thread != null =>
              HostProgramStatus.ready,
            CatchAsyncStatus.loading => HostProgramStatus.loading,
            _ => HostProgramStatus.error,
          },
          cannedReplies: [
            for (final reply in canned)
              if (!reply.archived) reply,
          ],
          composer: _composer,
          now: ref.watch(appClockProvider).now(),
          replying: _reply != null,
          handing: _handing,
          handlingError: _handlingError,
          replyError: _replyError,
          onBack: _back,
          onSettings: () => openHostProgramPage(
            context,
            widget.programId,
            HostProgramPage.assistant,
          ),
          onFilter: (filter) => setState(() => _filter = filter),
          onSelect: (row) => setState(() {
            _threadId = row.threadId;
            _clearErrors();
            leaveDraft();
            _composer.clear();
            _cannedReplyId = null;
          }),
          onCloseThread: () => setState(() {
            _threadId = null;
            _clearErrors();
            leaveDraft();
            _composer.clear();
          }),
          onOpenHousehold: (householdId) => openHostProgramPage(
            context,
            widget.programId,
            HostProgramPage.household,
            id: householdId,
          ),
          onHandling: (thread, by, state) =>
              unawaited(_handling(thread, by, state)),
          onCanned: (reply) {
            _cannedReplyId = reply.cannedReplyId;
            _composer.text = reply.textFor(thread?.summary.language);
          },
          onSavedReplies: () => unawaited(
            manageHostProgramSavedReplies(context, programId: widget.programId),
          ),
          onSend: (text) {
            if (thread != null) _send(thread, text);
          },
          onRetry: _refresh,
        ),
      ),
    );
  }
}
