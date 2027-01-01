import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_body.dart';
import 'package:catch_host_app/programs/planner/inbox/program_saved_reply_commands.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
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
  bool _previewFailed = false;
  ProgramAssistantPreview? _preview;
  ProgramAssistantSettingsChange? _failed;

  Future<void> _try(String text) async {
    setState(() {
      _previewing = true;
      _previewFailed = false;
    });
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
      _previewFailed = result == null;
      _preview = result;
    });
  }

  Future<void> _change(
    ProgramAssistantSettings current,
    ProgramAssistantSettingsChange change,
  ) async {
    // Each change is fenced by the revision the one before it returns.
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    _busy = true;
    setState(() => _failed = null);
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
    _busy = false;
    if (!ok) setState(() => _failed = change);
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
          status: read.hasError
              ? HostProgramStatus.error
              : settings == null
              ? HostProgramStatus.loading
              : HostProgramStatus.ready,
          settings: settings,
          failed: _failed,
          preview: _preview,
          previewing: _previewing,
          previewFailed: _previewFailed,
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
