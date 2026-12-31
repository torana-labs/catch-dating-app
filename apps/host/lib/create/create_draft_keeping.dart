import 'dart:async';

import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What leaving Create did with the draft.
enum CreateLeaving {
  /// The host changed nothing, so there is nothing to keep.
  nothing,
  saved,

  /// The phone could not store it. It is only in the open form.
  failed,
}

/// Keeps the create form on this phone as the host fills it in, so leaving or
/// losing the app loses nothing. It sends nothing to the event.
mixin CreateDraftKeeping {
  Ref get ref;
  CreateFlowArgs get args;
  CreateFlowState get state;
  set state(CreateFlowState value);

  /// The form with where the host is and the create command's exact request.
  EventDraft get draftToKeep;

  Timer? _timer;
  Future<void> _writing = Future.value();
  bool _changed = false;
  bool _finished = false;

  /// The host changed something: it is stored once they pause.
  void keepSoon() {
    if (_finished) return;
    _changed = true;
    _timer?.cancel();
    _timer = Timer(CatchMotion.searchDebounce, () => unawaited(_keepQuietly()));
  }

  /// Stops a store still waiting, for when the flow closes.
  void stopKeeping() => _timer?.cancel();

  /// Stores the draft now, after any store still running. Throws when the
  /// phone could not.
  Future<void> keepNow() async {
    _timer?.cancel();
    if (_finished) return;
    final draft = draftToKeep;
    final earlier = _writing;
    final commands = ref.read(createEventDraftControllerProvider.notifier);
    final writing = () async {
      try {
        await earlier;
      } on Object {
        // Whoever started that store has its error; this one is newer.
      }
      await commands.saveDraft(draft);
    }();
    _writing = writing;
    await writing;
  }

  /// A pause's store has nobody waiting, so a failure is only logged. Leaving
  /// stores again and tells the host.
  Future<void> _keepQuietly() async {
    try {
      await keepNow();
    } on Object catch (error, stackTrace) {
      if (ref.mounted) {
        logDraftError(error, stackTrace, 'keep the create draft');
      }
    }
  }

  /// Stores what the host changed before Create closes.
  Future<CreateLeaving> keepForLater() async {
    if (!_changed || _finished || draftToKeep.isEmpty) {
      return CreateLeaving.nothing;
    }
    state = state.copyWith(savingDraft: true, clearError: true);
    try {
      await keepNow();
      return CreateLeaving.saved;
    } on Object catch (error, stackTrace) {
      if (ref.mounted) {
        logDraftError(error, stackTrace, 'keep the create draft');
      }
      return CreateLeaving.failed;
    } finally {
      if (ref.mounted) state = state.copyWith(savingDraft: false);
    }
  }

  /// Takes the draft off this phone: the event is published, or the host
  /// deleted it. Nothing is stored after.
  Future<void> dropDraft() async {
    _finished = true;
    _timer?.cancel();
    final commands = ref.read(createEventDraftControllerProvider.notifier);
    try {
      try {
        await _writing;
      } on Object {
        // Logged where it was started.
      }
      await commands.deleteDraft(
        organizerId: args.organizer.id,
        draftId: state.draft.id,
      );
    } on Object catch (error, stackTrace) {
      // A draft left behind only shows in the list again.
      if (ref.mounted) {
        logDraftError(error, stackTrace, 'delete the create draft');
      }
    }
  }

  /// Logs a failed read or write of the phone's copy.
  void logDraftError(Object error, StackTrace stackTrace, String action) =>
      app_ops.logAppError(
        error,
        stackTrace: stackTrace,
        context: app_ops.AppErrorContext(
          operation: app_ops.AppOperation.localPersistence,
          action: action,
          resource: 'create_event_draft',
        ),
        logError: ref.read(errorLoggerProvider),
      );
}
