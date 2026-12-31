import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the changes to a published event on this phone while the host makes
/// them, so closing the editor or losing the app loses nothing. The event
/// itself is not touched.
mixin EditEventKeeping {
  Ref get ref;

  /// The changes as they stand.
  EventEdit get editToKeep;

  Timer? _timer;

  /// The changes the timer will store. State is out of reach once the page
  /// has closed.
  EventEdit? _next;
  bool _closed = false;

  // Held, so a change made just before the page closes is still kept.
  late EventEditRepository _edits;
  late ErrorLogger _logger;
  String? _uid;

  /// Call once from build.
  void startKeeping() {
    _edits = ref.read(eventEditRepositoryProvider);
    _logger = ref.read(errorLoggerProvider);
    _uid = ref.read(uidProvider).asData?.value;
    ref.listen(uidProvider, (_, uid) => _uid = uid.asData?.value);
    ref.onDispose(() {
      if (_timer?.isActive ?? false) unawaited(_keep(_next!));
    });
  }

  /// The host changed something: it is stored once they pause.
  void keepSoon() {
    if (_closed) return;
    _timer?.cancel();
    final edit = _next = editToKeep;
    _timer = Timer(CatchMotion.searchDebounce, () => unawaited(_keep(edit)));
  }

  /// Stores the changes now, or drops them when nothing differs any more.
  /// Answers whether the phone could.
  Future<bool> keepNow() => _keep(editToKeep);

  Future<bool> _keep(EventEdit edit) async {
    _timer?.cancel();
    final uid = _uid;
    if (_closed || uid == null) return false;
    return _write(
      () => edit.changed.isEmpty
          ? _edits.remove(
              organizerId: edit.organizerId,
              userId: uid,
              eventId: edit.eventId,
            )
          : _edits.save(userId: uid, edit: edit),
    );
  }

  /// Takes the changes off this phone: they are published, or the host threw
  /// them away. Nothing is stored after.
  Future<void> dropEdit() async {
    _timer?.cancel();
    _closed = true;
    final uid = _uid;
    if (uid == null) return;
    final edit = editToKeep;
    await _write(
      () => _edits.remove(
        organizerId: edit.organizerId,
        userId: uid,
        eventId: edit.eventId,
      ),
    );
  }

  Future<bool> _write(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } on Object catch (error, stackTrace) {
      app_ops.logAppError(
        error,
        stackTrace: stackTrace,
        context: const app_ops.AppErrorContext(
          operation: app_ops.AppOperation.localPersistence,
          action: 'keep the changes to an event',
          resource: 'event_edits',
        ),
        logError: _logger,
      );
      return false;
    }
  }
}
