import 'dart:async';

import 'package:catch_host_app/programs/planner/lodging/program_lodging_grid.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_programmes/domain/program_lodging_board.dart';
import 'package:catch_programmes/domain/program_lodging_review.dart';
import 'package:catch_programmes/domain/program_lodging_setup.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Asks the server where a party could move in the proposal on show.
typedef HostProgramLodgingPreview =
    Future<List<ProgramLodgingDestination>> Function(
      String proposalId,
      String partyId,
    );

/// Moves a party to a room, which makes a new proposal.
typedef HostProgramLodgingMove =
    Future<void> Function(
      String proposalId,
      String partyId,
      String inventoryId,
    );

/// The stay planner's proposal as a list beside its room board.
///
/// The list: the pane header, three numbers, what the proposal could not do,
/// the next decision (approve, then confirm each hotel and publish rooms to
/// guests) with planning again, the pages behind it, then the room-sharing
/// parties. The detail: the floor on show as a list or as the
/// hotel's floor map. Picking a party asks for its destinations; picking a
/// room shows why it fits or not; Move party proposes the change.
///
/// It keeps only the board selection. Every read and write goes back
/// through the callbacks, and a selection from an older proposal is
/// dropped when a new one arrives.
class HostProgramLodgingBody extends StatefulWidget {
  const HostProgramLodgingBody({
    super.key,
    required this.state,
    required this.review,
    required this.onBack,
    required this.onPreview,
    required this.onMove,
    required this.onDecide,
    required this.onMembership,
    required this.onEditSetup,
    required this.onRegenerate,
    required this.onRefresh,
  });

  final HostProgramLodgingState state;
  final ProgramLodgingReview review;
  final VoidCallback onBack;
  final HostProgramLodgingPreview onPreview;
  final HostProgramLodgingMove onMove;

  /// Runs a decision; a hotel confirmation names its hotel.
  final void Function(ProgramLodgingAction action, {String? hotelId}) onDecide;
  final VoidCallback onMembership;
  final VoidCallback onEditSetup;
  final VoidCallback onRegenerate;
  final VoidCallback onRefresh;

  @override
  State<HostProgramLodgingBody> createState() => _HostProgramLodgingBodyState();
}

/// What was pressed last in the list, so its button shows the wait and what
/// went wrong stands over it.
typedef _Pressed = ({_LodgingStep step, String? hotelId});

enum _LodgingStep {
  approve,
  confirmHotel,
  publish,
  regenerate,
  membership,
  setup,
}

class _HostProgramLodgingBodyState extends State<HostProgramLodgingBody> {
  _Pressed? _pressed;
  String? _partyId;
  String? _layerId;
  String? _destinationId;
  var _destinations = <ProgramLodgingDestination>[];
  var _layout = HostProgramLodgingGridLayout.list;
  var _previewPending = false;
  var _moving = false;
  var _boardOpen = false;
  var _epoch = 0;
  Object? _error;

  bool get _pending => _previewPending || _moving;
  ProgramLodgingProposal get _proposal => widget.review.proposal;

  @override
  void didUpdateWidget(covariant HostProgramLodgingBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.review.proposal.id != _proposal.id ||
        oldWidget.onMove != widget.onMove ||
        oldWidget.onPreview != widget.onPreview) {
      _epoch++;
      _partyId = null;
      _destinationId = null;
      _destinations = [];
      _previewPending = false;
      _error = null;
    }
  }

  Future<void> _select(ProgramLodgingBoardParty party) async {
    if (_pending || !party.canMove || widget.state.locked) return;
    final epoch = ++_epoch;
    final proposalId = _proposal.id;
    setState(() {
      _partyId = party.id;
      _destinationId = null;
      _destinations = [];
      _previewPending = true;
      _error = null;
    });
    try {
      final options = await widget.onPreview(proposalId, party.id);
      if (!mounted || epoch != _epoch) return;
      final ids = options.map((option) => option.inventoryId).toSet();
      if (ids.length != options.length ||
          !ids.every(
            (id) => widget.review.units.any((u) => u.inventoryId == id),
          )) {
        throw StateError('Invalid lodging destination projection');
      }
      setState(() => _destinations = options);
    } on Object catch (error) {
      if (mounted && epoch == _epoch) setState(() => _error = error);
    } finally {
      if (mounted && epoch == _epoch) setState(() => _previewPending = false);
    }
  }

  Future<void> _move() async {
    final party = widget.review.parties
        .where((p) => p.id == _partyId)
        .firstOrNull;
    final target = _destinations
        .where((d) => d.inventoryId == _destinationId && d.allowed)
        .firstOrNull;
    if (_pending || party == null || !party.canMove || target == null) return;
    final epoch = ++_epoch;
    final proposalId = _proposal.id;
    setState(() {
      _moving = true;
      _error = null;
    });
    try {
      await widget.onMove(proposalId, party.id, target.inventoryId);
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _partyId = null;
        _destinationId = null;
        _destinations = [];
      });
    } on Object catch (error) {
      if (mounted && epoch == _epoch) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  /// Leaves the board: the party, its destinations and the picked room go.
  /// A move on its way keeps the board open until it settles.
  void _closeBoard() {
    if (_moving) return;
    setState(() {
      _epoch++;
      _previewPending = false;
      _boardOpen = false;
      _partyId = null;
      _destinationId = null;
      _destinations = [];
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final review = widget.review;
    final layers = {
      for (final unit in review.units) unit.layerId: unit.layerLabel,
    };
    final layerId = layers.containsKey(_layerId)
        ? _layerId
        : layers.keys.firstOrNull;
    final state = widget.state;
    final proposal = _proposal;
    final approved = review.workflow['approvedProposalId'] == proposal.id;
    final published =
        review.workflow['guestPublishedProposalId'] == proposal.id;
    final retry = state.retryAction;
    final pressed = _pressed;

    /// Runs [run] and remembers what was pressed. While a call is on its way
    /// a second press does nothing, and a decision still in doubt comes first.
    VoidCallback press(
      _LodgingStep step,
      VoidCallback run, {
      String? hotelId,
    }) => () {
      if (state.busy) return;
      setState(() => _pressed = (step: step, hotelId: hotelId));
      run();
    };
    bool runs(_LodgingStep step, {String? hotelId}) =>
        state.busy && pressed == (step: step, hotelId: hotelId);
    CatchButtonStatus statusOf(_LodgingStep step) =>
        runs(step) ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    // What went wrong stands over the row that was pressed; what nobody
    // pressed, or a button did, is said over the button.
    final atRow = switch (pressed?.step) {
      _LodgingStep.confirmHotel ||
      _LodgingStep.regenerate ||
      _LodgingStep.membership ||
      _LodgingStep.setup => true,
      _ => false,
    };
    // The board says itself why a move or its rooms failed.
    final failure = switch (state.error) {
      final error? when _error == null => CatchNotice.inline(
        key: const ValueKey<String>('host-programme-lodging-error'),
        tone: CatchNoticeTone.danger,
        body: appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.event,
        ),
      ),
      _ => null,
    };
    final listPane = CatchPageBody.sections([
      CatchPaneHeader(
        title: l10n.hostProgramLodgingTitle,
        back: CatchTopBarBack(onPressed: widget.onBack),
      ),
      CatchMetricSection(
        children: [
          CatchMetricTile.stat(
            label: l10n.hostProgramLodgingGroupsStat,
            value: '${review.parties.length}',
          ),
          CatchMetricTile.stat(
            label: l10n.hostProgramRoomsTitle,
            value: '${review.units.length}',
          ),
          CatchMetricTile.stat(
            label: l10n.hostProgramRoomsWaiting,
            value: '${proposal.unplacedPartyIds.length}',
          ),
        ],
      ),
      CatchSection(
        title: l10n.hostProgramLodgingReview,
        action: CatchSectionAction(
          label: l10n.hostProgramLodgingRefresh,
          onPressed: retry == null ? widget.onRefresh : null,
        ),
        dividers: CatchSectionPlacement.spaced,
        children: [
          if (proposal.unplacedPartyIds.isNotEmpty)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              body: l10n.hostProgramLodgingUnplaced(
                count: proposal.unplacedPartyIds.length,
              ),
            ),
          if (!proposal.searchComplete)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              body: l10n.hostProgramLodgingBoundedSearch,
            ),
          for (final explanation in proposal.explanations)
            CatchNotice.inline(
              tone: CatchNoticeTone.neutral,
              body: explanation,
            ),
          if (published)
            CatchNotice.inline(
              tone: CatchNoticeTone.success,
              body: l10n.hostProgramLodgingPublished,
            ),
          if (!atRow) ?failure,
          if (!approved &&
              (retry == null || retry == ProgramLodgingAction.approve))
            CatchButton(
              key: const ValueKey<String>('host-programme-lodging-approve'),
              label: l10n.hostProgramLodgingApprove,
              fullWidth: true,
              status: statusOf(_LodgingStep.approve),
              onPressed: proposal.unplacedPartyIds.isNotEmpty
                  ? null
                  : press(
                      _LodgingStep.approve,
                      () => widget.onDecide(ProgramLodgingAction.approve),
                    ),
            ),
          if (retry == ProgramLodgingAction.publishGuests ||
              (approved && !published))
            CatchButton(
              key: const ValueKey<String>('host-programme-lodging-publish'),
              label: l10n.hostProgramLodgingPublish,
              fullWidth: true,
              status: statusOf(_LodgingStep.publish),
              onPressed:
                  retry == null || retry == ProgramLodgingAction.publishGuests
                  ? press(
                      _LodgingStep.publish,
                      () => widget.onDecide(ProgramLodgingAction.publishGuests),
                    )
                  : null,
            ),
        ],
      ),
      if (approved)
        CatchSection(
          title: l10n.hostProgramRoomsHotels,
          children: [
            if (pressed?.step == _LodgingStep.confirmHotel) ?failure,
            for (final hotelId in review.allocatedHotelIds)
              if (review.isHotelConfirmed(hotelId))
                CatchFactRow(
                  label: review.hotelLabels[hotelId] ?? hotelId,
                  value: l10n.hostProgramLodgingHotelConfirmed,
                )
              else
                CatchTaskRow.action(
                  title: review.hotelLabels[hotelId] ?? hotelId,
                  action: CatchRowEndAction(
                    key: ValueKey<String>(
                      'host-programme-lodging-confirm-$hotelId',
                    ),
                    label: l10n.hostProgramLodgingConfirm,
                    semanticLabel: l10n.hostProgramLodgingConfirmHotel(
                      hotel: review.hotelLabels[hotelId] ?? hotelId,
                    ),
                    busy: runs(_LodgingStep.confirmHotel, hotelId: hotelId),
                    onPressed:
                        retry == null ||
                            (retry == ProgramLodgingAction.confirmHotel &&
                                state.retryHotelId == hotelId)
                        ? press(
                            _LodgingStep.confirmHotel,
                            () => widget.onDecide(
                              ProgramLodgingAction.confirmHotel,
                              hotelId: hotelId,
                            ),
                            hotelId: hotelId,
                          )
                        : null,
                  ),
                ),
          ],
        ),
      CatchSection(
        children: [
          CatchLinkRow(
            key: const ValueKey<String>('host-programme-lodging-board'),
            title: l10n.hostProgramLodgingRoomBoard,
            value: '${review.units.length}',
            onTap: () => setState(() => _boardOpen = true),
          ),
          if (pressed?.step == _LodgingStep.setup) ?failure,
          CatchLinkRow(
            key: const ValueKey<String>('host-programme-lodging-setup'),
            title: l10n.hostProgramLodgingEditSetup,
            busy: runs(_LodgingStep.setup),
            onTap: retry == null
                ? press(_LodgingStep.setup, widget.onEditSetup)
                : null,
          ),
          if (pressed?.step == _LodgingStep.membership) ?failure,
          CatchLinkRow(
            key: const ValueKey<String>('host-programme-lodging-membership'),
            title: l10n.hostProgramLodgingMembershipTitle,
            busy: runs(_LodgingStep.membership),
            onTap: retry == null
                ? press(_LodgingStep.membership, widget.onMembership)
                : null,
          ),
          if (pressed?.step == _LodgingStep.regenerate) ?failure,
          CatchLinkRow(
            key: const ValueKey<String>('host-programme-lodging-regenerate'),
            title: l10n.hostProgramLodgingRegenerate,
            busy: runs(_LodgingStep.regenerate),
            onTap: retry == null
                ? press(_LodgingStep.regenerate, widget.onRegenerate)
                : null,
          ),
        ],
      ),
      CatchSection(
        title: l10n.hostProgramLodgingParties,
        children: [
          for (final party in review.parties)
            CatchPersonRow(
              key: ValueKey<String>('host-programme-lodging-party-${party.id}'),
              name: party.label,
              value: party.canMove ? null : l10n.hostProgramLodgingLocked,
              selected: party.id == _partyId,
              onTap: party.canMove && retry == null
                  ? () => unawaited(_select(party))
                  : null,
            ),
        ],
      ),
    ]);
    final visible = review.units.where((u) => u.layerId == layerId).toList();
    final target = _destinations
        .where((d) => d.inventoryId == _destinationId)
        .firstOrNull;
    final party = review.parties.where((p) => p.id == _partyId).firstOrNull;
    // A decision still in doubt comes before any move.
    final locked = retry != null;
    final boardFailure = switch (_error) {
      final error? => CatchNotice.inline(
        key: const ValueKey<String>('host-programme-lodging-board-error'),
        tone: CatchNoticeTone.danger,
        body: appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.event,
        ),
      ),
      null => null,
    };
    final boardPane = CatchPageBody.sections([
      CatchPaneHeader(
        title: l10n.hostProgramLodgingRoomBoard,
        kicker: party?.label,
        back: CatchTopBarBack(
          label: l10n.hostProgramLodgingTitle,
          onPressed: _closeBoard,
        ),
      ),
      CatchStack(
        children: [
          if (layers.length > 1)
            CatchChoiceField<String>(
              key: const ValueKey<String>('host-programme-lodging-floor'),
              label: l10n.hostProgramLodgingFloor,
              value: layerId,
              options: [
                for (final id in layers.keys)
                  CatchSelectionMenuItem(value: id, label: layers[id]!),
              ],
              onChanged: (value) => setState(() {
                _layerId = value;
                _destinationId = null;
              }),
            )
          else if (layerId != null)
            CatchFactRow(
              label: l10n.hostProgramLodgingFloor,
              value: layers[layerId]!,
            ),
          CatchPageTabBar<HostProgramLodgingGridLayout>.segmented(
            key: const ValueKey<String>('host-programme-lodging-layout'),
            selected: _layout,
            onChanged: (value) => setState(() => _layout = value),
            options: [
              CatchOption(
                value: HostProgramLodgingGridLayout.list,
                label: l10n.hostProgramLodgingList,
              ),
              CatchOption(
                value: HostProgramLodgingGridLayout.floorMap,
                label: l10n.hostProgramLodgingMap,
              ),
            ],
          ),
        ],
      ),
      if (target == null) ?boardFailure,
      HostProgramLodgingGrid(
        units: visible,
        parties: review.parties,
        layout: _layout,
        destinations: _destinations,
        selectedId: _destinationId,
        onPick: locked
            ? null
            : (id) {
                if (!_pending) setState(() => _destinationId = id);
              },
        onSelectParty: locked
            ? null
            : (partyId) {
                final party = review.parties
                    .where((p) => p.id == partyId)
                    .firstOrNull;
                if (party != null) unawaited(_select(party));
              },
      ),
      if (target != null)
        CatchStack(
          children: [
            CatchNotice.inline(
              key: const ValueKey<String>('host-programme-lodging-explanation'),
              tone: target.allowed
                  ? CatchNoticeTone.neutral
                  : CatchNoticeTone.warning,
              body: target.explanation,
            ),
            ?boardFailure,
            CatchButton(
              key: const ValueKey<String>('host-programme-lodging-move'),
              label: l10n.hostProgramLodgingMove,
              fullWidth: true,
              status: _moving
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: !locked && (party?.canMove ?? false) && target.allowed
                  ? () => unawaited(_move())
                  : null,
            ),
          ],
        ),
    ]);
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: _partyId != null || _boardOpen,
      children: [
        CatchPane(child: listPane),
        CatchPane(child: boardPane),
      ],
    );
  }
}
