import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'phone_import_pile_keeper.g.dart';

/// Saves one wedding's pile on this phone as the host works through it, and
/// gives it back when they return.
class PhoneImportPileKeeper {
  PhoneImportPileKeeper({
    required this.review,
    required this.store,
    required this.accountId,
    required this.programId,
    required this.organizerId,
    required this.weddingName,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final PhoneImportController review;
  final PhoneImportPileStore store;
  final String accountId;
  final String programId;
  final String organizerId;
  final String weddingName;
  final DateTime Function() _now;
  Timer? _timer;
  bool _closed = false;
  List<PhoneImportEntry> _entries = const [];
  Set<String> _added = const {};
  bool _agreed = false;

  /// Opens the pile left here last time. Opening it counts as using it.
  Future<void> open() async {
    try {
      final pile = await store.load(accountId, programId);
      if (_closed) return;
      if (pile != null && pile.organizerId == organizerId) {
        review.restore(pile);
        await store.save(_pile());
      }
      _remember();
      review.setKept(true);
    } on AppException {
      // The page says the contacts are not being kept; the next change tries
      // again.
      review.setKept(false);
    }
    if (!_closed) review.addListener(_changed);
  }

  void _changed() {
    if (_closed || !_differs) return;
    _timer?.cancel();
    _timer = Timer(CatchMotion.searchDebounce, () => unawaited(flush()));
  }

  bool get _differs =>
      !listEquals(_entries, review.entries) ||
      !setEquals(_added, review.addedIds) ||
      _agreed != review.sharingAgreed;

  void _remember() {
    _entries = review.entries;
    _added = review.addedIds;
    _agreed = review.sharingAgreed;
  }

  /// Saves what has changed since the last save, now.
  Future<void> flush() async {
    _timer?.cancel();
    if (_closed || !_differs) return;
    final pile = _pile();
    _remember();
    try {
      await store.save(pile);
      if (!_closed) review.setKept(true);
    } on AppException {
      _entries = const [];
      if (!_closed) review.setKept(false);
    }
  }

  PhoneImportPile _pile() => PhoneImportPile(
    accountId: accountId,
    programId: programId,
    organizerId: organizerId,
    weddingName: weddingName,
    savedAt: _now(),
    entries: review.entries,
    addedIds: review.addedIds,
    sharingAgreed: review.sharingAgreed,
  );

  /// Saves the last change and stops, before the review itself goes.
  void close() {
    if (_closed) return;
    unawaited(flush());
    _stop();
  }

  /// Stops and drops the pile: this account may not see the wedding any more.
  Future<void> drop() async {
    _stop();
    await store.remove(accountId, programId);
  }

  void _stop() {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    review.removeListener(_changed);
  }
}

// keepalive: session-root: it outlives the Host shell, which goes away at the
// moment this has to act.
/// Drops every pile on this phone when the host signs out.
@Riverpod(keepAlive: true)
void phoneImportSignOut(Ref ref) {
  ref.listen(uidProvider, fireImmediately: true, (_, next) {
    if (next.isLoading || !next.hasValue || next.value != null) return;
    // Another account reading its own piles drops these too.
    ref
        .read(phoneImportPileStoreProvider)
        .clear()
        .onError<AppException>((_, _) {})
        .ignore();
  });
}
