import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_body.dart';
import 'package:catch_host_app/programs/planner/inbox/program_saved_reply_commands.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_assistant_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// The guest assistant's settings (RbProgAssistant), from the
/// `programAssistantSettingViews` and `programSenderViews` read models. Each
/// switch or chip saves at once through `updateProgramAssistantSettings`,
/// fenced by the settings revision. The "Try it" preview belongs to the
/// assistant itself (WhatsApp lane W2).
class HostProgramAssistantScreen extends ConsumerStatefulWidget {
  const HostProgramAssistantScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramAssistantScreen> createState() =>
      _HostProgramAssistantScreenState();
}

class _HostProgramAssistantScreenState
    extends ConsumerState<HostProgramAssistantScreen> {
  bool _busy = false;
  bool _previewing = false;
  ProgramAssistantPreview? _preview;

  Future<void> _try(String text) async {
    final l10n = context.l10n;
    setState(() => _previewing = true);
    ProgramAssistantPreview? result;
    try {
      result = await ref
          .read(programInboxCommandsProvider)
          .previewAssistantReply(
            programId: widget.programId,
            text: text,
            requestId:
                'try-${DateTime.now().microsecondsSinceEpoch}-'
                '${_random.nextInt(1 << 30)}',
          );
    } on Object {
      result = null;
    }
    if (!mounted) return;
    setState(() {
      _previewing = false;
      if (result != null) _preview = result;
    });
    if (result == null) {
      showCatchNotice(
        context,
        l10n.hostProgramInboxTryItFailed,
        tone: CatchNoticeTone.danger,
      );
    }
  }

  Future<void> _change(
    ProgramAssistantSettings current,
    ProgramAssistantSettingsChange change,
  ) async {
    final l10n = context.l10n;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    var ok = true;
    try {
      await ref
          .read(programInboxCommandsProvider)
          .updateAssistantSettings(
            programId: widget.programId,
            change: change,
            expectedRevision: current.revision,
            requestId:
                'assistant-${DateTime.now().microsecondsSinceEpoch}-'
                '${_random.nextInt(1 << 30)}',
          );
    } on Object {
      ok = false;
    }
    container.invalidate(programAssistantSettingsProvider(widget.programId));
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      showCatchNotice(
        context,
        l10n.hostProgramInboxSaveFailed,
        tone: CatchNoticeTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programAssistantSettingsProvider(widget.programId)),
    );
    final settings = read.value?.value;
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-assistant-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramInboxTitle),
          title: l10n.hostProgramInboxAssistantTitle,
        ),
        body: HostProgramAssistantBody(
          status: read.error != null
              ? HostProgramStatus.error
              : settings == null
              ? HostProgramStatus.loading
              : HostProgramStatus.ready,
          error: read.error,
          settings: settings,
          onInvite: () => openHostProgramView(
            context,
            widget.programId,
            HostProgramView.team,
          ),
          busy: _busy,
          preview: _preview,
          previewing: _previewing,
          onTry: (text) => unawaited(_try(text)),
          onSavedReplies: () => unawaited(
            manageHostProgramSavedReplies(context, programId: widget.programId),
          ),
          onChange: (change) {
            if (settings != null) unawaited(_change(settings, change));
          },
          onRetry: () => ref.invalidate(
            programAssistantSettingsStreamProvider(widget.programId),
          ),
        ),
      ),
    );
  }
}
