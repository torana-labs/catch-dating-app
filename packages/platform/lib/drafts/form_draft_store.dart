import 'dart:async';

import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'form_draft_store.g.dart';

/// What someone typed into a long form and has not sent or saved yet, kept on
/// this device by form, in the storage phones leave out of their backups. One
/// account's drafts at a time: another account reading or writing drops what
/// the last one left. A draft left alone for [keptFor] goes too, and the
/// oldest go past [limit].
class FormDraftStore {
  FormDraftStore(this._storage, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const keptFor = Duration(days: 30);
  static const limit = 40;
  static const _key = 'form_drafts';

  final CommandJournalStorageOpener _storage;
  final DateTime Function() _now;

  Future<Map<String, Object?>?> load({
    required String account,
    required String form,
  }) => _transact(account, (drafts) => drafts[form]?.values);

  Future<void> save({
    required String account,
    required String form,
    required Map<String, Object?> values,
  }) => _transact(account, (drafts) {
    drafts[form] = (savedAt: _now(), values: values);
    final newest = drafts.keys.toList()
      ..sort((a, b) => drafts[b]!.savedAt.compareTo(drafts[a]!.savedAt));
    newest.skip(limit).forEach(drafts.remove);
  });

  Future<void> remove({required String account, required String form}) =>
      _transact(account, (drafts) {
        drafts.remove(form);
      });

  Future<T> _transact<T>(
    String account,
    T Function(Map<String, _Draft> drafts) change,
  ) async {
    final db = await _storage();
    return db.transact(_key, (state) {
      final drafts = _drafts(account, state);
      final result = change(drafts);
      state.clear();
      if (drafts.isNotEmpty) {
        state.addAll({
          'account': account,
          'drafts': {
            for (final MapEntry(:key, :value) in drafts.entries)
              key: {
                'savedAt': value.savedAt.millisecondsSinceEpoch,
                'values': value.values,
              },
          },
        });
      }
      return result;
    });
  }

  Map<String, _Draft> _drafts(String account, Map<String, Object?> state) {
    final saved = state['drafts'];
    return {
      if (state['account'] == account && saved is Map<String, Object?>)
        for (final MapEntry(:key, :value) in saved.entries) key: ?_read(value),
    };
  }

  /// One saved draft, or null when it is too old or not one.
  _Draft? _read(Object? value) {
    if (value case {
      'savedAt': final int savedAt,
      'values': final Map<String, Object?> values,
    }) {
      final at = DateTime.fromMillisecondsSinceEpoch(savedAt);
      if (!at.isBefore(_now().subtract(keptFor))) {
        return (savedAt: at, values: values);
      }
    }
    return null;
  }
}

typedef _Draft = ({DateTime savedAt, Map<String, Object?> values});

// keepalive: account-free: one connection's store per app process; each read
// and write names its account and drops any other's.
@Riverpod(keepAlive: true)
FormDraftStore formDraftStore(Ref ref) =>
    FormDraftStore(ref.watch(onDeviceStorageProvider));
