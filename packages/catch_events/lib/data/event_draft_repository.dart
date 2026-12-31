import 'dart:async';

import 'package:catch_account/account.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:collection/collection.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'event_draft_repository.g.dart';

/// Event drafts on this phone, kept for each organizer and signed-in host.
class EventDraftRepository {
  EventDraftRepository(this._errorLogger);

  static const maxDrafts = 20;
  static const maxStaleDays = 90;

  final ErrorLogger _errorLogger;
  final _changes = StreamController<String>.broadcast();

  void dispose() => unawaited(_changes.close());

  /// The drafts now and again after each save or delete made through this
  /// repository, newest first.
  Stream<List<EventDraft>> watchDrafts({
    required String organizerId,
    required String userId,
  }) {
    final key = _key(organizerId, userId);
    Future<List<EventDraft>> read() =>
        loadDrafts(organizerId: organizerId, userId: userId);
    late final StreamController<List<EventDraft>> drafts;
    StreamSubscription<List<EventDraft>>? changes;
    drafts = StreamController<List<EventDraft>>(
      onListen: () {
        // Listening before the first read, so a save made during it counts.
        changes = _changes.stream
            .where((changed) => changed == key)
            .asyncMap((_) => read())
            .listen(drafts.add, onError: drafts.addError);
        unawaited(
          read().then<void>(
            (first) {
              if (!drafts.isClosed) drafts.add(first);
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!drafts.isClosed) drafts.addError(error, stackTrace);
            },
          ),
        );
      },
      onCancel: () async {
        await changes?.cancel();
        await drafts.close();
      },
    );
    return drafts.stream;
  }

  SharedPreferences? _prefsInstance;

  Future<SharedPreferences> get _prefs async {
    _prefsInstance ??= await SharedPreferences.getInstance();
    return _prefsInstance!;
  }

  String _key(String organizerId, String userId) =>
      'event_drafts_${organizerId}_$userId';

  Future<List<EventDraft>> loadDrafts({
    required String organizerId,
    required String userId,
  }) async {
    final prefs = await _prefs;
    final jsonString = prefs.getString(_key(organizerId, userId));
    if (jsonString == null) return [];

    try {
      final allDrafts = EventDraft.listFromJson(jsonString);
      final staleThreshold = DateTime.now().subtract(
        const Duration(days: maxStaleDays),
      );
      final fresh = allDrafts
          .where((d) => d.savedAt.isAfter(staleThreshold))
          .toList();
      if (fresh.length != allDrafts.length) {
        await _writeDrafts(
          organizerId: organizerId,
          userId: userId,
          drafts: fresh,
          prefs: prefs,
        );
      }
      fresh.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return fresh;
    } catch (error, stackTrace) {
      _errorLogger.logAppException(
        normalizeBackendError(
          error,
          stackTrace: stackTrace,
          context: const BackendErrorContext(
            service: BackendService.local,
            action: 'load event drafts',
            resource: 'shared_preferences',
          ),
        ),
      );
      return [];
    }
  }

  Future<void> saveDraft({
    required String userId,
    required EventDraft draft,
  }) async {
    final prefs = await _prefs;
    final jsonString = prefs.getString(_key(draft.organizerId, userId));
    final drafts = jsonString != null
        ? EventDraft.listFromJson(jsonString)
        : <EventDraft>[];

    final existingIndex = drafts.indexWhere((d) => d.id == draft.id);
    if (existingIndex != -1) {
      drafts[existingIndex] = draft;
    } else {
      drafts.add(draft);
      while (drafts.length > maxDrafts) {
        final oldest = minBy<EventDraft, DateTime>(drafts, (d) => d.savedAt);
        if (oldest != null) drafts.remove(oldest);
      }
    }

    await prefs.setString(
      _key(draft.organizerId, userId),
      EventDraft.listToJson(drafts),
    );
    _changed(draft.organizerId, userId);
  }

  void _changed(String organizerId, String userId) {
    if (!_changes.isClosed) _changes.add(_key(organizerId, userId));
  }

  Future<void> deleteDraft({
    required String organizerId,
    required String userId,
    required String draftId,
  }) async {
    final prefs = await _prefs;
    final jsonString = prefs.getString(_key(organizerId, userId));
    if (jsonString == null) return;

    final drafts = EventDraft.listFromJson(jsonString);
    drafts.removeWhere((d) => d.id == draftId);
    await _writeDrafts(
      organizerId: organizerId,
      userId: userId,
      drafts: drafts,
      prefs: prefs,
    );
    _changed(organizerId, userId);
  }

  Future<void> _writeDrafts({
    required String organizerId,
    required String userId,
    required List<EventDraft> drafts,
    required SharedPreferences prefs,
  }) async {
    if (drafts.isEmpty) {
      await prefs.remove(_key(organizerId, userId));
    } else {
      await prefs.setString(
        _key(organizerId, userId),
        EventDraft.listToJson(drafts),
      );
    }
  }
}

@riverpod
EventDraftRepository eventDraftRepository(Ref ref) {
  final repository = EventDraftRepository(ref.watch(errorLoggerProvider));
  ref.onDispose(repository.dispose);
  return repository;
}

/// The signed-in host's drafts for one organizer, newest first, live: a draft
/// saved or finished in Create shows on the lists behind it.
@riverpod
Stream<List<EventDraft>> organizerEventDrafts(
  Ref ref, {
  required String organizerId,
}) {
  final drafts = ref.watch(eventDraftRepositoryProvider);
  return ref.watchSignedIn(
    'load drafts',
    (uid) => drafts.watchDrafts(organizerId: organizerId, userId: uid),
  );
}
