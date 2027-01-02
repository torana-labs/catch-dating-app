import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_sheet.dart';
import 'package:catch_host_app/live/formats/formats_courts_body.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_screen.dart';
import 'package:catch_host_app/live/formats/formats_courts_state.dart';
import 'package:catch_host_app/live/formats/formats_ticker.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The court board for court rotations (pickleball, padel), always on the
/// night theme: the round on court, its clock, who sits out and how fair
/// the morning has been, on a phone or a tablet at the desk.
///
/// It watches [hostFormatsCourtsControllerProvider] and turns Rotate now
/// into the existing rotation publish (`publishEventSuccessRotationRound`,
/// fenced by the plan's live-control revision) after a confirmation. Set up
/// opens the court setup.
class HostFormatsCourtsScreen extends ConsumerStatefulWidget {
  const HostFormatsCourtsScreen({super.key, required this.event, this.now});

  final Event event;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostFormatsCourtsScreen> createState() =>
      _HostFormatsCourtsScreenState();
}

class _HostFormatsCourtsScreenState
    extends ConsumerState<HostFormatsCourtsScreen>
    with HostFormatsTicker<HostFormatsCourtsScreen> {
  /// Why tonight's rounds could not be read to edit them.
  Object? _editError;

  /// The round being sent: whether it went out and is on the board.
  Future<bool>? _rotation;
  bool _editorWaits = false;

  @override
  DateTime? get fixedNow => widget.now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(hostFormatsCourtsControllerProvider(event));
    final rotate = ref.watch(
      EventSuccessController.publishRotationRoundMutation(state.nextRoundIndex),
    );
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.courts,
      child: Builder(
        builder: (context) {
          const key = ValueKey<String>('host-formats-courts-screen');
          final topBar = hostFormatsLiveTopBar(
            context,
            event: event,
            now: now,
            status: state.courts.isEmpty
                ? null
                : l10n.hostFormatsCourtsKicker(
                    players: state.players,
                    courts: state.courts.length,
                  ),
            action: CatchTopBarAction(
              label: l10n.hostFormatsCourtsSetUp,
              onPressed: _openSetup,
            ),
          );
          final body = HostFormatsCourtsBody(
            state: state,
            now: now,
            rotating: rotate.isPending,
            rotateError: failedMutationError(rotate),
            editError: _editError,
            editorWaits: _editorWaits,
            onRotate: () => unawaited(_rotate(state)),
            onEditRotations: () => unawaited(_editRotations()),
            onSetUp: _openSetup,
            onRetry: () => ref.retryFailedReads(
              state.error,
              composition: hostFormatsCourtsControllerProvider(event),
            ),
          );
          return CatchScreen(key: key, topBar: topBar, body: body);
        },
      ),
    );
  }

  void _openSetup() => unawaited(
    Navigator.of(context).push(
      // page-route: in-place -- takes the live event and its callbacks;
      // it gets a named route once it loads the event by id.
      MaterialPageRoute<void>(
        builder: (_) => HostFormatsCourtsSetupScreen(event: widget.event),
      ),
    ),
  );

  /// Opens the rotation editor the old console used on tonight's rounds,
  /// for players who have not opted out, saving through the existing
  /// rotation override.
  Future<void> _editRotations() async {
    final event = widget.event;
    // It opens once, however often it was asked.
    if (_editorWaits) return;
    setState(() {
      _editError = null;
      _editorWaits = true;
    });
    final read = await _readEditor();
    if (!mounted) return;
    setState(() => _editorWaits = false);
    // Who went on to another page meanwhile is not called back.
    if (read == null || ModalRoute.of(context)?.isCurrent == false) return;
    final (:assignments, :profiles, :revision) = read;
    var open = true;
    await showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventSuccessRotationOverrideSheet(
        assignments: assignments,
        participantProfiles: profiles,
        // The sheet says why it failed; once it is gone, the board does.
        onOverride: (rounds) => _saidHere(
          () => !open,
          EventSuccessController.overrideGuidedRotationsMutation.run(
            ref,
            (tx) => tx
                .get(eventSuccessControllerProvider.notifier)
                .overrideGuidedRotations(
                  eventId: event.id,
                  expectedRevision: revision,
                  rounds: rounds,
                ),
          ),
        ),
      ),
    );
    open = false;
  }

  /// What the rotation editor opens with; null when it does not open.
  Future<
    ({
      List<EventSuccessAssignment> assignments,
      List<PublicProfile> profiles,
      int revision,
    })?
  >
  _readEditor() async {
    final event = widget.event;
    // A round being sent changes what the editor saves on, so it waits until
    // that round is on the board.
    if (_rotation case final rotation?) {
      final sent = await rotation;
      if (!sent || !mounted) return null;
    }
    final revision = ref
        .read(hostFormatsCourtsControllerProvider(event))
        .liveControlRevision;
    try {
      final rotations = await ref.readFirstValue(
        watchEventSuccessRotationAssignmentsProvider(event.id).future,
      );
      // The editor opens on this screen: once it is gone, stop reading.
      if (!mounted) return null;
      final preferences = await ref.readFirstValue(
        watchEventSuccessPreferencesProvider(event.id).future,
      );
      final optedOut = {
        for (final preference in preferences)
          if (preference.guidedRotationsOptedOut) preference.uid,
      };
      final assignments = [
        for (final assignment in rotations)
          if (!optedOut.contains(assignment.uid)) assignment,
      ];
      final key = eventSuccessPeerUidsKey(
        eventSuccessAssignmentParticipantUids(assignments),
      );
      if (!mounted) return null;
      // provider-graph: ownership-widget-async:_HostFormatsCourtsScreenState._readEditor:await:eventSuccessAssignmentPeerProfilesProvider.future watch CAT156 -- Reads the players' names once to open the editor. Their provider owns the read; the screen keeps only why the editor did not open, said on the board until the next try.
      final profiles = key.isEmpty
          ? const <PublicProfile>[]
          : await ref.read(
              eventSuccessAssignmentPeerProfilesProvider(key).future,
            );
      if (assignments.isEmpty) return null;
      return (assignments: assignments, profiles: profiles, revision: revision);
    } on Object catch (error) {
      if (mounted) setState(() => _editError = error);
      return null;
    }
  }

  /// Runs [save], and keeps why it failed for this page when [closed].
  Future<void> _saidHere(bool Function() closed, Future<void> save) async {
    try {
      await save;
    } on Object catch (error) {
      if (mounted && closed()) setState(() => _editError = error);
      rethrow;
    }
  }

  Future<void> _rotate(HostFormatsCourtsState state) async {
    final l10n = context.l10n;
    final round = state.nextRoundIndex;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostFormatsRotateConfirmTitle(number: round + 1),
      message: l10n.hostFormatsRotateConfirmBody,
      confirmLabel: l10n.hostFormatsRotateConfirm,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _editError = null);
    final rotation = _rotation = _sendRound(state);
    await rotation;
    if (identical(_rotation, rotation)) _rotation = null;
  }

  Future<bool> _sendRound(HostFormatsCourtsState state) async {
    final round = state.nextRoundIndex;
    final provider = hostFormatsCourtsControllerProvider(widget.event);
    final shown = Completer<void>();
    final board = ref.listenManual(provider, (_, now) {
      if (now.liveControlRevision != state.liveControlRevision &&
          !shown.isCompleted) {
        shown.complete();
      }
    });
    try {
      await EventSuccessController.publishRotationRoundMutation(round).run(
        ref,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .publishGuidedRotationRound(
              eventId: widget.event.id,
              roundIndex: round,
              expectedRevision: state.liveControlRevision,
              confirmed: true,
            ),
      );
      // The board hears of it a moment later.
      await shown.future.timeout(
        BusinessRules.roundOnBoardWait,
        onTimeout: () {},
      );
      return true;
    } on Object {
      // It is said under the round.
      return false;
    } finally {
      board.close();
    }
  }
}
