import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_create_body.dart';
import 'package:catch_host_app/programs/planner/program_message_body.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_assistant_views_repository.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A planned message (RbProgMessage): new, or the one [momentId] names.
///
/// Approve and schedule runs `upsertOrganizerMoment` then
/// `armOrganizerMoment`; Save draft runs only the upsert. Both carry the
/// planner anchor, so the message moves with its function or flight.
class HostProgramMessageScreen extends ConsumerStatefulWidget {
  const HostProgramMessageScreen({
    super.key,
    required this.programId,
    this.momentId,
    this.functionId,
    this.template,
  });

  final String programId;
  final String? momentId;

  /// What a new message starts as: tied to this function, with this text.
  final String? functionId;
  final ProgramMessageTemplate? template;

  @override
  ConsumerState<HostProgramMessageScreen> createState() =>
      _HostProgramMessageScreenState();
}

class _HostProgramMessageScreenState
    extends ConsumerState<HostProgramMessageScreen> {
  late final String _momentId =
      widget.momentId ??
      ref.read(hostProgramPlannerCommandsProvider.notifier).newMessageId();
  ProgramMessageDraft? _draft;
  bool _saving = false;
  String? _error;

  ProgramMessageDraft _initial(
    HostProgramState program,
    ProgramPlannedMessages messages,
  ) {
    final existing = messages.messages
        .where((message) => message.momentId == widget.momentId)
        .firstOrNull;
    if (existing != null) {
      return ProgramMessageDraft(
        anchorKind: existing.anchorKind,
        anchorId: existing.anchorId,
        offsetMinutes: existing.offsetMinutes ?? -1440,
        scheduledAt: existing.scheduledAt,
        audience: existing.audience ?? ProgramMessageAudience.everyone,
        template: existing.template ?? ProgramMessageTemplate.functionStarting,
        name: existing.name,
        audienceFunctionId: existing.audienceFunctionId,
      );
    }
    final template = widget.template ?? ProgramMessageTemplate.functionStarting;
    // Asking for replies goes before the reply-by date, or on a date the
    // planner picks, to whoever has not answered.
    final asksReply = template == ProgramMessageTemplate.rsvpReminder;
    final function = asksReply
        ? null
        : program.functions
                  .where((function) => function.functionId == widget.functionId)
                  .firstOrNull ??
              program.functions.firstOrNull;
    final byDeadline =
        asksReply &&
        hostProgramRepliesOpen(
          program.program,
          ref.read(appClockProvider).now(),
        );
    return ProgramMessageDraft(
      anchorKind: byDeadline
          ? ProgramMessageAnchorKind.deadline
          : function == null
          ? ProgramMessageAnchorKind.date
          : ProgramMessageAnchorKind.function,
      anchorId: function?.functionId,
      offsetMinutes: byDeadline
          ? hostProgramReplyReminderOffset
          : template.leadMinutes,
      scheduledAt: null,
      audience: asksReply
          ? ProgramMessageAudience.notReplied
          : function == null || widget.template == null
          ? ProgramMessageAudience.everyone
          : ProgramMessageAudience.coming,
      template: template,
      name: '',
    );
  }

  Future<void> _pickDate(ProgramMessageDraft draft) async {
    final l10n = context.l10n;
    final day = await showCatchBottomSheet<DateTime>(
      context: context,
      builder: (_) => HostProgramDaySheet(
        title: l10n.hostProgramMessageSendOn,
        today: ref.read(appClockProvider).now(),
        value: draft.scheduledAt,
      ),
    );
    if (day == null || !mounted) return;
    setState(
      () => _draft = ProgramMessageDraft(
        anchorKind: draft.anchorKind,
        anchorId: draft.anchorId,
        offsetMinutes: draft.offsetMinutes,
        // Date messages go at 10 AM on the chosen day.
        scheduledAt: DateTime(day.year, day.month, day.day, 10),
        audience: draft.audience,
        template: draft.template,
        name: draft.name,
        audienceFunctionId: draft.audienceFunctionId,
      ),
    );
  }

  Future<void> _save({
    required ProgramMessageDraft draft,
    required String sender,
    required bool approve,
  }) async {
    final l10n = context.l10n;
    final functions = ref
        .read(hostProgramControllerProvider(widget.programId))
        .functions;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(hostProgramPlannerCommandsProvider.notifier)
          .saveMessage(
            programId: widget.programId,
            senderConnectionId: sender,
            momentId: _momentId,
            approve: approve,
            draft: ProgramMessageDraft(
              anchorKind: draft.anchorKind,
              anchorId: draft.anchorId,
              offsetMinutes: draft.offsetMinutes,
              scheduledAt: draft.scheduledAt,
              audience: draft.audience,
              template: draft.template,
              audienceFunctionId: draft.audienceFunctionId,
              name: draft.name.isEmpty
                  ? hostProgramMessageName(
                      l10n,
                      draft.template,
                      functions
                          .where((f) => f.functionId == draft.anchorId)
                          .firstOrNull,
                    )
                  : draft.name,
            ),
          );
      // The planned messages are a listener and show the saved one.
      if (!mounted) return;
      hostWorkspaceBack(
        context,
        fallback: context.namedLocation(
          Routes.hostProgramWorkspaceScreen.name,
          pathParameters: {'programId': widget.programId},
        ),
      );
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.hostProgramMessageSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = ref.watch(hostProgramControllerProvider(widget.programId));
    final messages = catchAsyncStateFromAsyncValue(
      ref.watch(programPlannedMessagesProvider(widget.programId)),
    );
    final roster = catchAsyncStateFromAsyncValue(
      ref.watch(programArrivalsStreamProvider(widget.programId, null)),
    );
    final loaded = messages.value;
    final ready = program.status == HostProgramStatus.ready && loaded != null;
    // Only a new message starts from nothing: an id this program does not have
    // would otherwise be saved over another message. A staff alert has its own
    // page, and saving it here would send it to guests.
    final missing =
        ready &&
        _draft == null &&
        widget.momentId != null &&
        !loaded.messages.any(
          (message) =>
              message.momentId == widget.momentId && message.alert == null,
        );
    final draft = ready && !missing
        ? _draft ??= _initial(program, loaded)
        : null;
    final senderRead = catchAsyncStateFromAsyncValue(
      ref.watch(programMessageSenderProvider(widget.programId)),
    );
    final sender = senderRead.value;
    final canSave =
        draft != null && draft.isComplete && sender != null && !_saving;
    return CatchRoot(
      format: programFormat(program.program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-message-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramClose, close: true),
          kicker: program.program?.title,
          title: widget.momentId == null
              ? l10n.hostProgramMessageNewTitle
              : l10n.hostProgramMessageEditTitle,
        ),
        dock: draft == null
            ? null
            : CatchDock(
                primary: CatchDockAction(
                  label: l10n.hostProgramMessageApprove,
                  loading: _saving,
                  onPressed: canSave
                      ? () => unawaited(
                          _save(draft: draft, sender: sender, approve: true),
                        )
                      : null,
                ),
                secondary: CatchDockAction(
                  label: l10n.hostProgramMessageSaveDraft,
                  onPressed: canSave
                      ? () => unawaited(
                          _save(draft: draft, sender: sender, approve: false),
                        )
                      : null,
                ),
              ),
        body: missing
            ? CatchPageBody.screen(
                child: CatchErrorState(
                  key: const ValueKey<String>('host-programme-message-missing'),
                  title: l10n.hostProgramMessageMissingTitle,
                  message: l10n.hostProgramMessageMissingBody,
                  actions: const [CatchErrorBackButton()],
                ),
              )
            : draft == null
            ? HostProgramStateBody(
                status: messages.error != null
                    ? HostProgramStatus.error
                    : program.status,
                onRetry: () {
                  ref
                      .read(hostProgramReadActionsProvider)
                      .refresh(hostProgramReads(widget.programId));
                  ref.invalidate(
                    programPlannedMessagesProvider(widget.programId),
                  );
                  ref.invalidate(
                    programSenderViewStreamProvider(widget.programId),
                  );
                },
              )
            : HostProgramMessageBody(
                draft: draft,
                functions: program.functions,
                flights: [
                  for (final row
                      in roster.value?.rows ?? const <ArrivalsRosterRow>[])
                    (
                      row.legId,
                      '${row.flightNumber ?? row.guestDisplayName}'
                          ' · ${row.partyLabel ?? row.guestDisplayName}',
                    ),
                ],
                flightsError: roster.hasData ? null : roster.error,
                onRetryFlights: () => ref.invalidate(
                  programArrivalsStreamProvider(widget.programId, null),
                ),
                hasReplyBy: program.program?.replyBy != null,
                kind: program.program?.kind ?? ProgramKind.wedding,
                whatsapp:
                    program.program?.whatsapp ??
                    ProgramWhatsappConfirmation.notAsked,
                onConfirmWhatsapp: program.program?.asksWhatsapp != true
                    ? null
                    : (termsVersion) => ref
                          .read(hostProgramPlannerCommandsProvider.notifier)
                          .confirmWhatsapp(
                            programId: widget.programId,
                            termsVersion: termsVersion,
                          ),
                hostName: program.program?.title ?? '',
                // Say there is no sender only once the read has answered.
                hasSender: sender != null || senderRead.isLoading,
                error: _error,
                onChanged: (next) => setState(() => _draft = next),
                onPickDate: () => unawaited(_pickDate(draft)),
              ),
      ),
    );
  }
}
