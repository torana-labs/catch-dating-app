import 'dart:async';

import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'phone_import_pile_store.g.dart';

/// Keeps each wedding's picked contacts on this phone, in the storage phones
/// leave out of their backups. One account's piles at a time: another account
/// reading or writing drops what the last one left, as signing out does. A
/// pile left alone for [keptFor] goes too.
class PhoneImportPileStore {
  PhoneImportPileStore({required this.storage, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const keptFor = Duration(days: 30);
  static const _key = 'phone_import_piles';
  static const _version = 1;

  final Future<CommandJournalStorage> Function() storage;
  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast();

  /// The account's piles now and after each change.
  Stream<List<PhoneImportPile>> watchAll(String accountId) {
    late final StreamController<List<PhoneImportPile>> piles;
    StreamSubscription<void>? changes;
    Future<void> read() async {
      try {
        final all = await loadAll(accountId);
        if (!piles.isClosed) piles.add(all);
      } on AppException catch (error, stack) {
        if (!piles.isClosed) piles.addError(error, stack);
      }
    }

    piles = StreamController(
      onListen: () {
        changes = _changes.stream.listen((_) => unawaited(read()));
        unawaited(read());
      },
      onCancel: () async {
        await changes?.cancel();
        await piles.close();
      },
    );
    return piles.stream;
  }

  Future<List<PhoneImportPile>> loadAll(String accountId) =>
      _transact(accountId, (piles) => List.unmodifiable(piles.values));

  Future<PhoneImportPile?> load(String accountId, String programId) =>
      _transact(accountId, (piles) => piles[programId]);

  Future<void> save(PhoneImportPile pile) async {
    await _transact(pile.accountId, (piles) {
      if (pile.total == 0) {
        piles.remove(pile.programId);
      } else {
        piles[pile.programId] = pile;
      }
    });
    _changed();
  }

  Future<void> remove(String accountId, String programId) async {
    await _transact(accountId, (piles) {
      piles.remove(programId);
    });
    _changed();
  }

  /// Drops every pile on this phone, whoever's it was.
  Future<void> clear() async {
    await _guarded((db) => db.transact(_key, (state) => state.clear()));
    _changed();
  }

  // The last save of a screen that is closing can end after this does.
  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void dispose() => unawaited(_changes.close());

  Future<T> _transact<T>(
    String accountId,
    T Function(Map<String, PhoneImportPile> piles) change,
  ) => _guarded(
    (db) => db.transact(_key, (state) {
      final oldest = _now().subtract(keptFor);
      final saved = state['piles'];
      final piles = <String, PhoneImportPile>{
        if (state['version'] == _version &&
            state['accountId'] == accountId &&
            saved is List)
          for (final value in saved)
            if (PhoneImportPile.fromJson(accountId, value) case final pile?
                when !pile.savedAt.isBefore(oldest))
              pile.programId: pile,
      };
      final result = change(piles);
      state.clear();
      if (piles.isNotEmpty) {
        state.addAll({
          'version': _version,
          'accountId': accountId,
          'piles': [for (final pile in piles.values) pile.toJson()],
        });
      }
      return result;
    }),
  );

  Future<T> _guarded<T>(
    Future<T> Function(CommandJournalStorage db) run,
  ) async {
    try {
      return await run(await storage());
    } on AppException {
      rethrow;
    } on Object {
      throw const BackendOperationException(
        code: 'phone-import-pile-unavailable',
        message: 'The picked contacts could not be kept on this phone.',
        context: BackendErrorContext(
          service: BackendService.local,
          action: 'keep picked contacts on this phone',
        ),
      );
    }
  }
}

// keepalive: account-free: one connection's store per Host app process; each
// read and write names its account and drops any other's.
@Riverpod(keepAlive: true)
PhoneImportPileStore phoneImportPileStore(Ref ref) {
  final store = PhoneImportPileStore(
    storage: ref.watch(onDeviceStorageProvider),
  );
  ref.onDispose(store.dispose);
  return store;
}

/// The signed-in host's piles on this phone, read again after each change.
@riverpod
Stream<List<PhoneImportPile>> phoneImportPiles(Ref ref, String accountId) =>
    ref.watch(phoneImportPileStoreProvider).watchAll(accountId);
