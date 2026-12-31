import 'dart:async';
import 'dart:convert';

import 'package:catch_account/account.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'event_edit_repository.g.dart';

/// Changes to published events that wait on this phone, kept for each
/// organizer and signed-in host. They go nowhere until the host publishes
/// them, or after [keptFor].
class EventEditRepository {
  EventEditRepository(this._errorLogger, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const keptFor = Duration(days: 90);

  final ErrorLogger _errorLogger;
  final DateTime Function() _now;
  final _changes = StreamController<String>.broadcast();
  Future<void> _writing = Future.value();

  void dispose() => unawaited(_changes.close());

  static String _key(String organizerId, String userId) =>
      'event_edits_${organizerId}_$userId';

  /// The organizer's waiting edits now and after each change made here, by
  /// event.
  Stream<Map<String, EventEdit>> watch({
    required String organizerId,
    required String userId,
  }) async* {
    final key = _key(organizerId, userId);
    // Listening before the first read, so a save made during it counts.
    final changes = StreamController<void>();
    final listening = _changes.stream
        .where((changed) => changed == key)
        .listen((_) => changes.add(null), onDone: changes.close);
    try {
      yield await _read(key);
      await for (final _ in changes.stream) {
        yield await _read(key);
      }
    } finally {
      await listening.cancel();
      unawaited(changes.close());
    }
  }

  Future<void> save({required String userId, required EventEdit edit}) =>
      _change(
        _key(edit.organizerId, userId),
        (edits) => edits[edit.eventId] = edit,
      );

  Future<void> remove({
    required String organizerId,
    required String userId,
    required String eventId,
  }) => _change(_key(organizerId, userId), (edits) => edits.remove(eventId));

  /// One write at a time, so a save never puts back what a later one dropped.
  Future<void> _change(
    String key,
    void Function(Map<String, EventEdit> edits) change,
  ) {
    final earlier = _writing;
    Future<void> write() async {
      try {
        await earlier;
      } on Object {
        // Whoever started that write has its error; this one is newer.
      }
      final edits = await _read(key);
      change(edits);
      final prefs = await SharedPreferences.getInstance();
      if (edits.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(
          key,
          jsonEncode([for (final edit in edits.values) edit.toJson()]),
        );
      }
      if (!_changes.isClosed) _changes.add(key);
    }

    return _writing = write();
  }

  Future<Map<String, EventEdit>> _read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(key);
    if (saved == null) return {};
    final oldest = _now().subtract(keptFor);
    final edits = <String, EventEdit>{};
    for (final value in jsonDecode(saved) as List) {
      // One edit this build cannot read never hides the rest.
      try {
        final edit = EventEdit.fromJson(
          Map<String, dynamic>.from(value! as Map),
        );
        if (edit.savedAt.isAfter(oldest)) edits[edit.eventId] = edit;
      } on Object catch (error, stackTrace) {
        _errorLogger.logAppException(
          normalizeBackendError(
            error,
            stackTrace: stackTrace,
            context: const BackendErrorContext(
              service: BackendService.local,
              action: 'load event edits',
              resource: 'shared_preferences',
            ),
          ),
        );
      }
    }
    return edits;
  }
}

// keepalive: account-free: one store per Host app process, so a write started
// as the editor closes finishes; each read and write names its account.
@Riverpod(keepAlive: true)
EventEditRepository eventEditRepository(Ref ref) {
  final repository = EventEditRepository(ref.watch(errorLoggerProvider));
  ref.onDispose(repository.dispose);
  return repository;
}

/// The signed-in host's waiting edits for one organizer, by event, live.
@riverpod
Stream<Map<String, EventEdit>> organizerEventEdits(
  Ref ref, {
  required String organizerId,
}) {
  final edits = ref.watch(eventEditRepositoryProvider);
  return ref.watchSignedIn(
    'load event edits',
    (uid) => edits.watch(organizerId: organizerId, userId: uid),
  );
}
