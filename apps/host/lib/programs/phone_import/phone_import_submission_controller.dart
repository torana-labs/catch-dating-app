import 'dart:async';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_programmes/data/phone_import_adapter.dart';
import 'package:catch_programmes/data/phone_import_retry_store.dart';
import 'package:catch_programmes/domain/phone_import_batch.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';

enum PhoneImportSubmissionPhase {
  loading,

  /// Nothing is on its way: the host works through the pile.
  review,

  /// People are being added to the guest list.
  adding,

  /// A lot went out and no answer came back, so it may have gone through.
  retry,

  /// The saved lot could not be read.
  recovery,
}

// provider-graph: ownership-listenable:PhoneImportSubmissionController:reactive-state planned CAT156 -- PhoneImportSubmissionController is a verified existing business-state Listenable owner (the EventPreferencesEditorController entry is the shared abstract base). Migrate its manual loaded/operation/error publication to an immutable generated owner in the bounded CAT156 slice, preserving identity, cancellation, in-flight deduplication and any journal/idempotency guarantees.
/// Puts ready people on the guest list through the canonical gateway, a lot
/// at a time: each is checked first, saved, then sent. Whoever is refused
/// goes back to the pile with why; the rest leave it. A saved lot whose
/// answer never came is only sent again when the host asks.
class PhoneImportSubmissionController extends ChangeNotifier {
  PhoneImportSubmissionController({
    required this.review,
    required this.adapter,
    required this.retryStore,
    required this.accountId,
    required this.programId,
    required this.organizerId,
    required Map<PhoneImportFamilySide, String> familySideLabels,
    this.savePile,
  }) : familySideLabels = Map.unmodifiable(familySideLabels) {
    review.setSubmissionLocked(true);
  }

  /// The most guests one request carries.
  static const lotSize = 100;

  final PhoneImportController review;
  final PhoneImportAdapter adapter;
  final PhoneImportRetryStore retryStore;
  final String accountId;
  final String programId;
  final String organizerId;
  final Map<PhoneImportFamilySide, String> familySideLabels;

  /// Saves the pile without the people just added, before the lot they went
  /// in is forgotten.
  final Future<void> Function()? savePile;

  PhoneImportSubmissionPhase _phase = PhoneImportSubmissionPhase.loading;
  PhoneImportBatch? _batch;
  AppException? _error;
  bool _disposed = false;
  bool _initialized = false;
  bool _addingAll = false;
  bool _checking = false;
  bool _dismissing = false;
  Future<void> _turn = Future.value();

  /// Done once the lost lot is settled or left alone. Null without one.
  Completer<void>? _lost;

  PhoneImportSubmissionPhase get phase => _phase;

  /// The lot that is on its way, or whose answer never came.
  PhoneImportBatch? get batch => _batch;
  AppException? get error => _error;

  /// False only until the saved lot is read, or when it cannot be.
  bool get canAdd =>
      _phase != PhoneImportSubmissionPhase.loading &&
      _phase != PhoneImportSubmissionPhase.recovery;
  bool get canRetry => _phase == PhoneImportSubmissionPhase.retry;

  /// What the host pressed last and still waits for: everyone ready going on
  /// the list, the lost lot being checked, or left alone.
  bool get addingAll => _addingAll;
  bool get checking => _checking;
  bool get dismissing => _dismissing;

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    try {
      final saved = await retryStore.load(accountId, programId);
      if (_disposed) return;
      if (saved != null && saved.organizerId != organizerId) {
        throw const PermissionException(
          'The saved review belongs to a different planner.',
        );
      }
      _batch = saved;
      if (saved != null) review.startSending(saved.entryIds);
      _setPhase(
        saved == null
            ? PhoneImportSubmissionPhase.review
            : PhoneImportSubmissionPhase.retry,
      );
    } catch (error) {
      _fail(error, PhoneImportSubmissionPhase.recovery);
    }
  }

  /// Runs [work] once what was asked before it is done.
  Future<T> _inTurn<T>(Future<T> Function() work) async {
    final before = _turn;
    final done = Completer<void>();
    _turn = done.future;
    await before;
    try {
      return await work();
    } finally {
      done.complete();
    }
  }

  /// Adds every ready person, or only [id], after whoever is on the way and
  /// once a lot whose answer was lost is settled.
  /// Returns how many are now on the guest list who were not before.
  Future<int> add([String? id]) async {
    if (!canAdd || _disposed) return 0;
    final wanted = {
      for (final entry in review.ready)
        if ((id == null || entry.id == id) && !review.sending(entry)) entry.id,
    };
    if (wanted.isEmpty) return 0;
    _error = null;
    if (id == null) _addingAll = true;
    review.startSending(wanted);
    final added = await _inTurn(() => _add(wanted));
    if (id == null) _addingAll = false;
    // A lot whose answer was lost stays as it was sent.
    review.stopSending(wanted.difference({...?_batch?.entryIds}));
    _tell();
    return added;
  }

  Future<int> _add(Set<String> ids) async {
    await _lost?.future;
    final wanted = [
      for (final entry in review.ready)
        if (ids.contains(entry.id)) entry,
    ];
    if (_disposed || wanted.isEmpty) return 0;
    _setPhase(PhoneImportSubmissionPhase.adding);
    var added = 0;
    for (var start = 0; start < wanted.length; start += lotSize) {
      if (_lost case final lost?) {
        await lost.future;
        if (_disposed) return added;
        _setPhase(PhoneImportSubmissionPhase.adding);
      }
      final lot = await _check(wanted.skip(start).take(lotSize).toList());
      if (_disposed || _phase != PhoneImportSubmissionPhase.adding) {
        return added;
      }
      if (lot == null) continue;
      added += await _send(lot);
      if (_disposed || _phase == PhoneImportSubmissionPhase.review) {
        return added;
      }
    }
    if (_lost == null) _setPhase(PhoneImportSubmissionPhase.review);
    return added;
  }

  /// Asks the guest list about [entries] without adding anyone, and leaves
  /// out whoever it refuses. Null when nobody is left to send.
  Future<PhoneImportBatch?> _check(List<PhoneImportEntry> entries) async {
    var lot = entries;
    try {
      while (lot.isNotEmpty) {
        final batch = PhoneImportBatch.fromReview(
          review: PhoneImportController.review(lot),
          accountId: accountId,
          programId: programId,
          organizerId: organizerId,
          familySideLabels: familySideLabels,
        );
        final result = await adapter.preview(batch);
        if (_disposed) return null;
        if (result.rowErrors.isEmpty) return batch;
        final issues = _issues(batch, result);
        review.markIssues(issues);
        lot = [
          for (final entry in lot)
            if (!issues.containsKey(entry.id)) entry,
        ];
      }
    } catch (error) {
      // Nothing was sent, so the pile is as it was.
      _fail(error, PhoneImportSubmissionPhase.review);
    }
    return null;
  }

  Future<int> _send(PhoneImportBatch batch) async {
    try {
      // Saved before it is sent, so an answer that never comes can be checked
      // after a restart.
      await retryStore.save(batch);
    } catch (error) {
      // Not saved, so not sent: the page says why and the pile stays.
      _fail(error, PhoneImportSubmissionPhase.review);
      return 0;
    }
    if (_disposed) return 0;
    _batch = batch;
    try {
      final result = await adapter.commit(batch);
      if (_disposed) return 0;
      return await _settle(batch, result);
    } catch (error) {
      _fail(error, PhoneImportSubmissionPhase.retry);
      return 0;
    }
  }

  /// The answer names everyone in [batch] as added or refused, so the saved
  /// lot is done with either way.
  Future<int> _settle(
    PhoneImportBatch batch,
    ProgramManifestImportResult result,
  ) async {
    final issues = _issues(batch, result);
    final added = [
      for (final id in batch.entryIds)
        if (!issues.containsKey(id)) id,
    ];
    review
      ..markAdded(added)
      ..markIssues(issues);
    await savePile?.call();
    if (_disposed) return added.length;
    await retryStore.clear(batch);
    _forget(batch);
    return added.length;
  }

  static Map<String, String> _issues(
    PhoneImportBatch batch,
    ProgramManifestImportResult result,
  ) => {
    for (final row in result.rowErrors) batch.entryIds[row.index]: row.message,
  };

  /// Sends the saved lot again as it was. The same guests are never added
  /// twice. Returns how many are on the guest list with it.
  Future<int> retry() async {
    if (!canRetry || _checking || _dismissing || _disposed) return 0;
    _checking = true;
    _error = null;
    _tell();
    final added = await _retry();
    _checking = false;
    _tell();
    return added;
  }

  Future<int> _retry() async {
    final batch = _batch;
    if (!canRetry || _disposed || batch == null) return 0;
    try {
      final checked = await adapter.preview(batch);
      if (_disposed) return 0;
      // Refused now, so it cannot go as it was. The pile still has them all.
      final added = checked.rowErrors.isEmpty
          ? await _settle(batch, await adapter.commit(batch))
          : 0;
      if (_disposed) return added;
      if (checked.rowErrors.isNotEmpty) {
        review.markIssues(_issues(batch, checked));
        await retryStore.clear(batch);
        if (_disposed) return 0;
        _forget(batch);
      }
      _setPhase(PhoneImportSubmissionPhase.review);
      return added;
    } catch (error) {
      _fail(error, PhoneImportSubmissionPhase.retry);
      return 0;
    }
  }

  /// Stops asking about the saved lot. Whoever was in it is still in the
  /// pile, and adding someone who did go through does not repeat them.
  Future<void> dismissPending() async {
    if (!canRetry || _checking || _dismissing || _disposed) return;
    _dismissing = true;
    _error = null;
    _tell();
    await _dismiss();
    _dismissing = false;
    _tell();
  }

  Future<void> _dismiss() async {
    final batch = _batch;
    if (!canRetry || _disposed || batch == null) return;
    try {
      await retryStore.clear(batch);
      if (_disposed) return;
      _forget(batch);
      _setPhase(PhoneImportSubmissionPhase.review);
    } catch (error) {
      _fail(error, PhoneImportSubmissionPhase.retry);
    }
  }

  void _fail(Object error, PhoneImportSubmissionPhase next) {
    if (_disposed) return;
    _error = normalizeBackendError(
      error,
      context: const BackendErrorContext(
        service: BackendService.unknown,
        action: 'add wedding guests from the phone',
        resource: 'phone-import',
      ),
    );
    _setPhase(next);
  }

  void _forget(PhoneImportBatch batch) {
    _batch = null;
    review.stopSending(batch.entryIds);
  }

  void _setPhase(PhoneImportSubmissionPhase value) {
    _phase = value;
    if (canRetry) {
      _lost ??= Completer();
    } else {
      _lost?.complete();
      _lost = null;
    }
    review.setSubmissionLocked(!canAdd);
    _tell();
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _lost?.complete();
    _lost = null;
    adapter.dispose();
    // The route owns and disposes the review after this controller. Retained
    // commands remain private to their original account/wedding until resolved.
    super.dispose();
  }
}
