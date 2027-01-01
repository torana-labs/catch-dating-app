import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Saves an organizer's event defaults for a screen that edits some of them:
/// Event defaults, and Getting paid for the payment details.
///
/// Each save is kept on the phone before it is sent, with its exact
/// revision. One that is not confirmed (offline, or a lost answer) stays,
/// and either screen offers to send the same request again before any other
/// change, because it may already have reached the server.
mixin HostEventDefaultsSaving<W extends ConsumerStatefulWidget>
    on ConsumerState<W> {
  /// Whose defaults are edited.
  String get defaultsOrganizerId;

  /// Where an unconfirmed save waits; replaced in tests.
  ManagerEventSetupDefaultsJournal get defaultsJournal;

  ManagerEventSetupDefaultsUpdateRequest? _unresolved;
  bool _sending = false;

  /// A save is on its way; another is not sent until it is over.
  bool get savingDefaults => _sending;

  /// A save went through, or did not.
  void defaultsSaveEnded({required bool saved}) {}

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
  /// has it. A failure leaves it for Retry.
  Future<void> _send(ManagerEventSetupDefaultsUpdateRequest request) async {
    if (_sending) return;
    setState(() => _sending = true);
    var kept = false;
    var saved = false;
    try {
      final uid = await _uid();
      if (uid == null || !mounted) return;
      await HostEventCommands.defaultsMutation.run(ref, (tx) async {
        await defaultsJournal.save(userId: uid, request: request);
        kept = true;
        await tx
            .get(managerEventSetupDefaultsRepositoryProvider)
            .update(request);
        await defaultsJournal.clear(userId: uid, request: request);
      });
      saved = true;
      if (mounted) setState(() => _unresolved = null);
    } on Object {
      // The mutation shows the error; what the phone kept waits for Retry.
      if (kept && mounted) setState(() => _unresolved = request);
    } finally {
      _sending = false;
      if (mounted) {
        setState(() {});
        defaultsSaveEnded(saved: saved);
      }
    }
  }

  /// Every save is fenced on the defaults view as last read, so a second one
  /// waits for the first: false when nothing was sent.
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
