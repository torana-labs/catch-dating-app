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

  /// Changes made while a save is on its way, oldest first. Each goes once the
  /// one before it is saved, with the defaults it was made from.
  final _queued =
      <({ManagerEventSetupDefaults from, ManagerEventSetupPreferences next})>[];

  /// Outlives the page, for what still waits when it closes.
  late final ProviderContainer _container;

  /// The defaults as the last save left them. The page reads its own copy,
  /// which is a moment behind; a change made in that moment builds on these.
  ManagerEventSetupDefaults? _saved;

  /// The collection methods at [_saved]'s revision. A save's answer doesn't
  /// carry them, so they are null when this page can't know them.
  OrganizerCollectionMethods? _savedMethods;

  /// A save is on its way; another is not sent until it is over.
  bool get savingDefaults => _sending;

  /// A save went through, or did not.
  void defaultsSaveEnded({required bool saved}) {}

  /// A save did not go through after the page had closed.
  void defaultsSaveFailedLater() {}

  /// The defaults as last known: the page's own copy, or what the last save
  /// left while that copy is still behind it.
  ManagerEventSetupDefaults? get newestDefaults {
    final current = catchAsyncStateFromAsyncValue(
      ref.read(managerEventSetupDefaultsViewProvider(defaultsOrganizerId)),
    ).value?.defaults;
    return current == null ? null : _newest(current);
  }

  /// The collection methods as last known, as [newestDefaults] are.
  OrganizerCollectionMethods get newestCollectionMethods {
    final view = _view;
    final read = view?.collectionMethods ?? OrganizerCollectionMethods.allOff;
    final current = view?.defaults;
    return current == null || identical(_newest(current), current)
        ? read
        : _savedMethods ?? read;
  }

  ManagerEventSetupDefaultsView? get _view => catchAsyncStateFromAsyncValue(
    ref.read(managerEventSetupDefaultsViewProvider(defaultsOrganizerId)),
  ).value;

  /// The collection methods at [revision], or null when this page never had
  /// them.
  OrganizerCollectionMethods? _methodsAt(int revision) {
    final view = _view;
    if (view?.defaults?.preferencesRevision == revision) {
      return view!.collectionMethods;
    }
    return _saved?.preferencesRevision == revision ? _savedMethods : null;
  }

  /// Sends the unconfirmed save again; null while there is none.
  void Function()? get retryDefaultsSave {
    final request = _unresolved;
    return request == null ? null : () => unawaited(_send(request));
  }

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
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
    _sending = true;
    if (mounted) setState(() {});
    var saved = false;
    try {
      await HostEventCommands.defaultsMutation.run(_container, (tx) async {
        final uid = await tx.get(uidProvider.future);
        if (uid == null) {
          throw const SignInRequiredException('save event defaults');
        }
        await defaultsJournal.save(userId: uid, request: request);
        final methods = switch (request.changes['collectionMethods']) {
          {'value': final value?} => OrganizerCollectionMethods.fromJson(value),
          _ => mounted ? _methodsAt(request.expectedRevision) : null,
        };
        try {
          final receipt = await tx
              .get(managerEventSetupDefaultsRepositoryProvider)
              .update(request);
          _saved = receipt.current;
          // Someone else's save since then may have changed them.
          _savedMethods =
              receipt.current.preferencesRevision == receipt.appliedRevision
              ? methods
              : null;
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
        if (!saved) _queued.clear();
        if (_queued.isNotEmpty) {
          final (:from, :next) = _queued.removeAt(0);
          _saveChange(from, next);
        }
        defaultsSaveEnded(saved: saved);
      } else if (saved) {
        _sendWhatWaits();
      } else {
        _queued.clear();
        defaultsSaveFailedLater();
      }
    }
  }

  /// The page has closed, and only the last save knows the defaults now. What
  /// waited for it still goes.
  void _sendWhatWaits() {
    while (_queued.isNotEmpty) {
      final (:from, :next) = _queued.removeAt(0);
      final request = _changeOf(from, next, _saved!);
      if (request.changes.isEmpty) continue;
      unawaited(_send(request));
      return;
    }
  }

  /// Whether the server answered no. It looks for this request's own receipt
  /// before it checks the defaults, so the request never took effect and could
  /// only be refused again. Without the permission no try can go through; what
  /// an earlier one may have saved shows with the next read.
  static bool _turnedDown(Object error) =>
      isBackendCommandRefusal(error) ||
      error is PermissionException ||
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

  /// Saves what [next] changes of the page's own copy. While another save is on
  /// its way it waits for it, and the page may show it as chosen.
  bool saveDefaults(ManagerEventSetupPreferences next) {
    final current = catchAsyncStateFromAsyncValue(
      ref.read(managerEventSetupDefaultsViewProvider(defaultsOrganizerId)),
    ).value?.defaults;
    if (current == null) return false;
    if (_sending && _unresolved == null) {
      _queued.add((from: current, next: next));
      return true;
    }
    return _saveChange(current, next);
  }

  bool _saveChange(
    ManagerEventSetupDefaults from,
    ManagerEventSetupPreferences next,
  ) => _save((_, current) => _changeOf(from, next, _newest(current)));

  static ManagerEventSetupDefaultsUpdateRequest _changeOf(
    ManagerEventSetupDefaults from,
    ManagerEventSetupPreferences next,
    ManagerEventSetupDefaults newest,
  ) => ManagerEventSetupDefaultsUpdateRequest.forChange(
    current: from,
    on: newest,
    requestId: hostEventRequestId(),
    next: _withNewestMessages(from.preferences, next, newest.preferences),
  );

  /// The two automatic messages are saved as one value, so the one [next] leaves
  /// as it was takes what [newest] has.
  static ManagerEventSetupPreferences _withNewestMessages(
    ManagerEventSetupPreferences from,
    ManagerEventSetupPreferences next,
    ManagerEventSetupPreferences newest,
  ) {
    // Both are off until set.
    const off = EventAutoMessages(thankYou: false, arrival: false);
    final chosen = next.autoMessages;
    if (chosen == null || chosen == from.autoMessages) return next;
    final before = from.autoMessages ?? off;
    final now = newest.autoMessages ?? off;
    return next.copyWith(
      autoMessages: EventAutoMessages(
        thankYou: chosen.thankYou == before.thankYou
            ? now.thankYou
            : chosen.thankYou,
        arrival: chosen.arrival == before.arrival
            ? now.arrival
            : chosen.arrival,
      ),
    );
  }

  /// Makes [next], and the collection [methods], out of the defaults as last
  /// known; see [newestDefaults] and [newestCollectionMethods].
  bool saveNewestDefaults(
    ManagerEventSetupPreferences next, {
    OrganizerCollectionMethods? methods,
  }) => _save((view, current) {
    final newest = _newest(current);
    final request = ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: newest,
      requestId: hostEventRequestId(),
      next: next,
    );
    if (methods == null) return request;
    // Methods this page can't know at that revision are changed from the ones
    // it read, so the server turns the save down if they are not the newest.
    final known = identical(newest, current) || _savedMethods != null;
    return ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
      current: known ? newest : current,
      currentMethods: newestCollectionMethods,
      requestId: request.requestId,
      next: methods,
      changes: request.changes,
    );
  });
}
