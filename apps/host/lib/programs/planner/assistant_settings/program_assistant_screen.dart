import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_body.dart';
import 'package:catch_host_app/programs/planner/inbox/program_saved_reply_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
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
  /// Changes not in the read settings yet: saved first, then the ones to save.
  final _saved = <ProgramAssistantSettingsChange>[];
  final _waiting = <ProgramAssistantSettingsChange>[];

  /// What the last save answered; the read catches up with it.
  int _revision = 0;
  bool _saving = false;
  bool _previewing = false;
  bool _previewFailed = false;
  ProgramAssistantPreview? _preview;
  List<ProgramAssistantSettingsChange> _failed = const [];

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

  /// Shows [change] at once and saves it after the ones before it. When one
  /// fails, it and those still waiting are taken back.
  Future<void> _change(
    ProgramAssistantSettings read,
    ProgramAssistantSettingsChange change,
  ) async {
    setState(() {
      _failed = const [];
      _waiting.add(change);
    });
    if (_saving) return;
    _saving = true;
    _revision = max(_revision, read.revision);
    final commands = ref.read(programInboxCommandsProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    while (_waiting.isNotEmpty) {
      final next = _waiting.first;
      try {
        final saved = await commands.updateAssistantSettings(
          programId: widget.programId,
          change: next,
          expectedRevision: _revision,
          requestId:
              'assistant-${DateTime.now().microsecondsSinceEpoch}-'
              '${_random.nextInt(1 << 30)}',
        );
        _revision = saved.revision;
        _saved.add(next);
        _waiting.removeAt(0);
      } on Object {
        _failed = [..._waiting];
        _waiting.clear();
      }
    }
    _saving = false;
    container.invalidate(programAssistantSettingsProvider(widget.programId));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programAssistantSettingsProvider(widget.programId)),
    );
    final settings = read.value?.value;
    if (settings != null && !_saving && settings.revision >= _revision) {
      _saved.clear();
    }
    final shown = settings == null
        ? null
        : [..._saved, ..._waiting].fold(settings, _changed);
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-assistant-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramInboxTitle),
          kicker: ref.watch(
            hostProgramControllerProvider(
              widget.programId,
            ).select((state) => state.program?.title),
          ),
          title: l10n.hostProgramInboxAssistantTitle,
        ),
        body: HostProgramAssistantBody(
          status: read.hasError
              ? HostProgramStatus.error
              : settings == null
              ? HostProgramStatus.loading
              : HostProgramStatus.ready,
          settings: shown,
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

/// [settings] with [change] in them.
ProgramAssistantSettings _changed(
  ProgramAssistantSettings settings,
  ProgramAssistantSettingsChange change,
) => ProgramAssistantSettings(
  programId: settings.programId,
  enabled: change.enabled ?? settings.enabled,
  languages: change.languages ?? settings.languages,
  replyWithin: change.replyWithin ?? settings.replyWithin,
  escalationStaffUids:
      change.escalationStaffUids ?? settings.escalationStaffUids,
  neverDoes: settings.neverDoes,
  tone: settings.tone,
  dailyTokenBudget: settings.dailyTokenBudget,
  answerTopics: change.answerTopics ?? settings.answerTopics,
  attachmentReads: change.attachmentReads ?? settings.attachmentReads,
  revision: settings.revision,
  usesDefaults: settings.usesDefaults,
  sender: settings.sender,
  staff: settings.staff,
);
