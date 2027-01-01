import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Saves an organizer's event defaults for a screen that edits some of them:
/// Event defaults, and Getting paid for the payment details.
///
/// Each save is kept on the phone before it is sent, with its exact
/// revision. One that is not confirmed (offline, or a lost answer) stays,
/// and either screen offers to send the same request again before any other
/// change, because it may already have reached the server. One the server
/// turned down is over: it is let go, and the screen says why.
mixin HostEventDefaultsSaving<W extends ConsumerStatefulWidget>
    on ConsumerState<W> {
  /// Whose defaults are edited.
  String get defaultsOrganizerId;

  /// Where an unconfirmed save waits; replaced in tests.
  ManagerEventSetupDefaultsJournal get defaultsJournal;

  ManagerEventSetupDefaultsUpdateRequest? _unresolved;
  bool _sending = false;

  /// The defaults as the last save left them. The page reads its own copy,
  /// which is a moment behind; a change made in that moment builds on these.
  ManagerEventSetupDefaults? _saved;

  /// A save is on its way; another is not sent until it is over.
  bool get savingDefaults => _sending;

  /// A save went through, or did not.
  void defaultsSaveEnded({required bool saved}) {}

  /// The defaults as last known: the page's own copy, or what the last save
  /// left while that copy is still behind it.
  ManagerEventSetupDefaults? get newestDefaults {
    final current = catchAsyncStateFromAsyncValue(
      ref.read(managerEventSetupDefaultsViewProvider(defaultsOrganizerId)),
    ).value?.defaults;
    return current == null ? null : _newest(current);
  }

  /// Sends the unconfirmed save again; null while there is none.
  void Function()? get retryDefaultsSave {
    final request = _unresolved;
    return request == null ? null : () => unawaited(_send(request));
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadUnresolved());
  }

  Future<String?> _uid() => ref.readFirstValue(uidProvider.future);

  Future<void> _loadUnresolved() async {
    try {
      final uid = await _uid();
      if (uid == null) return;
      final pending = await defaultsJournal.load(
        userId: uid,
        organizerId: defaultsOrganizerId,
      );
      if (mounted) setState(() => _unresolved = pending);
    } on Object {
      // An unreadable journal leaves editing as it was; the next save
      // writes a fresh one.
    }
  }

  /// Keeps [request] on the phone, sends it, and lets it go once the server
  /// has it or has turned it down. Any other failure leaves it for Retry.
  Future<void> _send(ManagerEventSetupDefaultsUpdateRequest request) async {
    if (_sending) return;
    setState(() => _sending = true);
    var saved = false;
    try {
      final uid = await _uid();
      if (uid == null || !mounted) return;
      await HostEventCommands.defaultsMutation.run(ref, (tx) async {
        await defaultsJournal.save(userId: uid, request: request);
        try {
          final receipt = await tx
              .get(managerEventSetupDefaultsRepositoryProvider)
              .update(request);
          _saved = receipt.current;
        } on Object catch (error) {
          if (_turnedDown(error)) {
            await _letGo(uid, request);
          } else if (mounted) {
            setState(() => _unresolved = request);
          }
          rethrow;
        }
        await _letGo(uid, request);
        saved = true;
      });
    } on Object {
      // The screen shows the mutation's error.
    } finally {
      _sending = false;
      if (mounted) {
        setState(() {});
        defaultsSaveEnded(saved: saved);
      }
    }
  }

  /// Whether the server answered no. It looks for this request's own receipt
  /// first, so the request never took effect and could only be refused again.
  static bool _turnedDown(Object error) =>
      isBackendCommandRefusal(error) ||
      error is AppException && error.code == managerDefaultsChangedCode;

  Future<void> _letGo(
    String uid,
    ManagerEventSetupDefaultsUpdateRequest request,
  ) async {
    await defaultsJournal.clear(userId: uid, request: request);
    if (mounted) setState(() => _unresolved = null);
  }

  /// [current], or what the last save left while [current] is still behind it.
  ManagerEventSetupDefaults _newest(ManagerEventSetupDefaults current) {
    final saved = _saved;
    return saved != null &&
            saved.organizerId == current.organizerId &&
            saved.preferencesRevision > current.preferencesRevision
        ? saved
        : current;
  }

  /// Every save is fenced on the defaults as last known, so a second one waits
  /// for the first: false when nothing was sent.
  bool _save(
    ManagerEventSetupDefaultsUpdateRequest Function(
      ManagerEventSetupDefaultsView view,
      ManagerEventSetupDefaults current,
    )
    build,
  ) {
    if (_sending || _unresolved != null) return false;
    final view = catchAsyncStateFromAsyncValue(
      ref.read(managerEventSetupDefaultsViewProvider(defaultsOrganizerId)),
    ).value;
    final current = view?.defaults;
    if (view == null || current == null) return false;
    final request = build(view, current);
    if (request.changes.isEmpty) return false;
    unawaited(_send(request));
    return true;
  }

  bool saveDefaults(ManagerEventSetupPreferences next) => _save(
    (_, current) => ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: current,
      on: _newest(current),
      requestId: hostEventRequestId(),
      next: next,
    ),
  );

  /// Makes [next] out of the defaults as last known; see [newestDefaults].
  bool saveNewestDefaults(ManagerEventSetupPreferences next) => _save(
    (_, current) => ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: _newest(current),
      requestId: hostEventRequestId(),
      next: next,
    ),
  );

  /// The collection methods are saved together, the unchanged ones as the
  /// defaults view last read them.
  bool saveCollectionMethods(OrganizerCollectionMethods next) => _save(
    (view, current) =>
        ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
          current: current,
          currentMethods: view.collectionMethods,
          requestId: hostEventRequestId(),
          next: next,
        ),
  );
}
