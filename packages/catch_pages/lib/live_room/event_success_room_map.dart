import 'dart:async';

import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/responsive/component_breakpoints.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

part 'event_success_attendee_spatial_row.dart';

typedef EventSuccessSpatialPreview =
    Future<List<EventSuccessSpatialDestination>> Function(
      EventSuccessAssignment assignment,
    );
typedef EventSuccessSpatialReassign =
    Future<void> Function(
      EventSuccessAssignment assignment,
      String destinationUnitId,
      EventSuccessSpatialScope scope,
    );

/// Shared normalized room map used by Host and attendee runtimes.
///
/// When callbacks are omitted the map is read-only. Interactive Host mode owns
/// selection, destination explanations, explicit confirmation, and an additive
/// large-screen drag affordance; tap placement remains available everywhere.
class EventSuccessRoomMap extends StatefulWidget {
  const EventSuccessRoomMap({
    super.key,
    required this.layout,
    required this.assignments,
    this.profiles = const [],
    this.exclusionAlertUids = const {},
    this.activityKind,
    this.onPreview,
    this.onReassign,
    this.onConfirmPosition,
    this.onReleasePinned,
    this.initialSelectedUid,
    this.showHeader = true,
    this.viewerUid,
  });

  final EventSuccessLayout layout;
  final List<EventSuccessAssignment> assignments;
  final List<PublicProfile> profiles;
  final Set<String> exclusionAlertUids;
  final ActivityKind? activityKind;
  final EventSuccessSpatialPreview? onPreview;
  final EventSuccessSpatialReassign? onReassign;
  final Future<void> Function(EventSuccessAssignment assignment)?
  onConfirmPosition;
  final Future<void> Function(EventSuccessAssignment assignment)?
  onReleasePinned;
  final String? initialSelectedUid;
  final bool showHeader;

  /// The person looking at the map. Their own table takes the event's color
  /// and every other one shows its name alone: a guest's map knows only where
  /// they are, so it says nothing about who else sits where. The guest
  /// companion passes the signed-in guest; the Host console leaves it null.
  final String? viewerUid;

  bool get interactive => onPreview != null && onReassign != null;

  @override
  State<EventSuccessRoomMap> createState() => _EventSuccessRoomMapState();
}

class _EventSuccessRoomMapState extends State<EventSuccessRoomMap> {
  EventSuccessAssignment? _selected;
  var _destinations = const <EventSuccessSpatialDestination>[];
  String? _destinationUnitId;
  var _scope = EventSuccessSpatialScope.pinned;
  final _writes = WritesInTurn<void>();

  /// The selected guest's possible places are being read.
  var _previewing = false;

  /// Counts the picks; only the last one's places are drawn.
  int _previewTurn = 0;

  /// The guests whose change is asked for and not done yet.
  final _saving = <String>[];

  /// Why the selected guest's places could not be read.
  Object? _error;

  /// Why a guest's place was not saved, by guest: another guest's move does
  /// not take it down.
  final _unsaved = <String, Object>{};

  /// The host chose a place or how long it holds before the places were read,
  /// so the recommendation does not replace it.
  bool _chosePlace = false;
  bool _choseScope = false;
  String? _lastActionKey;
  DateTime? _lastActionAt;

  @override
  void initState() {
    super.initState();
    _scheduleInitialSelection();
  }

  @override
  void didUpdateWidget(covariant EventSuccessRoomMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = _selected;
    if (selected != null) {
      _selected = widget.assignments
          .where((candidate) => candidate.uid == selected.uid)
          .firstOrNull;
      if (_selected == null) {
        _destinations = const [];
        _destinationUnitId = null;
      }
    }
    if (oldWidget.initialSelectedUid != widget.initialSelectedUid) {
      _scheduleInitialSelection();
    }
  }

  void _scheduleInitialSelection() {
    final initialSelectedUid = widget.initialSelectedUid;
    if (initialSelectedUid == null || !widget.interactive) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selected?.uid == initialSelectedUid) return;
      final assignment = widget.assignments
          .where((candidate) => candidate.uid == initialSelectedUid)
          .firstOrNull;
      if (assignment != null) unawaited(_selectAssignment(assignment));
    });
  }

  @override
  Widget build(BuildContext context) {
    final profileByUid = {
      for (final profile in widget.profiles) profile.uid: profile,
    };
    final assignmentsByUnit = <String, List<EventSuccessAssignment>>{};
    for (final assignment in widget.assignments) {
      final unitId = assignment.layoutUnitId;
      if (unitId == null) continue;
      assignmentsByUnit.putIfAbsent(unitId, () => []).add(assignment);
    }
    final destinationByUnit = {
      for (final destination in _destinations) destination.unitId: destination,
    };
    EventSuccessLayoutUnit? unitById(String? unitId) => unitId == null
        ? null
        : widget.layout.units.where((unit) => unit.id == unitId).firstOrNull;
    // Room reading order: front row first, left to right, then the layout's
    // own order for units that share a cell.
    final units = [...widget.layout.units]..sort(_compareReadingOrder);
    final activityKind = widget.activityKind;
    final format = activityKind == null
        ? null
        : catchFormatForActivity(activityKind);
    // Each unit: its label, who sits there (or why it can't take the
    // selected attendee) and how full it is. The drag target keeps its accept
    // rules; a tap places only while an attendee is selected and the unit is
    // a valid destination.
    final tiles = <Widget>[];
    for (final unit in units) {
      final assignments = assignmentsByUnit[unit.id] ?? const [];
      final destination = destinationByUnit[unit.id];
      final invalid = destination != null && !destination.valid;
      final reason = destination?.reason == null
          ? null
          : _reasonLabel(context, destination!.reason!);
      final alert = assignments.any(
        (assignment) => widget.exclusionAlertUids.contains(assignment.uid),
      );
      final selectedDestination = _destinationUnitId == unit.id;
      final attendeeSelected = _selected != null;
      // Units are choices only while a Host is placing an attendee. Until
      // then (and always on the guest's read-only map) they are plain tiles at
      // full strength, so only a refused destination ever looks disabled. A
      // pending save keeps the choices live, so the map doesn't flash faded.
      final choosing = widget.interactive && attendeeSelected;
      final onTap = !choosing || invalid
          ? null
          : () => _chooseDestination(unit.id);
      final status =
          reason ??
          (selectedDestination
              ? context.l10n.eventSuccessRoomMapSelectedDestination
              : alert
              ? context.l10n.eventSuccessRoomMapNeedsAttention
              : context.l10n.eventSuccessRoomMapAvailable);
      // An empty table says so, so every tile carries the same three lines
      // and a row's tiles stand level.
      final occupants =
          _occupantSummary(context, assignments, profileByUid) ??
          context.l10n.eventSuccessRoomMapOpen;
      if (widget.viewerUid case final viewerUid?) {
        final own = assignments.any((seat) => seat.uid == viewerUid);
        tiles.add(
          CatchSurface(
            key: ValueKey<String>('event_success.room.unit.${unit.id}'),
            block: own ? CatchSurfaceBlock.spotlight : CatchSurfaceBlock.tile,
            color: !own
                ? null
                : CatchSurfaceColor.values
                      .where((color) => color.format == format)
                      .first,
            padding: CatchSurfacePadding.md,
            child: CatchText(
              own
                  ? context.l10n.eventSuccessRoomMapOwnUnit(
                      unitLabel: unit.label,
                    )
                  : unit.label,
              variant: CatchTextVariant.titleRow,
            ),
          ),
        );
        continue;
      }
      final tile = Semantics(
        container: true,
        excludeSemantics: true,
        button: choosing,
        enabled: !choosing || onTap != null,
        selected: selectedDestination,
        label: context.l10n.eventSuccessRoomMapUnitSemantics(
          unitLabel: unit.label,
          occupied: assignments.length,
          capacity: unit.capacity,
          status: status,
        ),
        onTap: onTap,
        child: !choosing
            ? CatchSurface(
                key: ValueKey<String>('event_success.room.unit.${unit.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CatchText(unit.label, variant: CatchTextVariant.titleRow),
                    gapH4,
                    CatchText(
                      _occupancyLabel(context, unit, assignments),
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                      numeric: true,
                    ),
                    gapH4,
                    CatchText(
                      occupants,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                    if (alert) ...[
                      gapH8,
                      CatchBadge(
                        label: context.l10n.eventSuccessRoomMapNeedsAttention,
                        tone: CatchBadgeTone.warning,
                      ),
                    ],
                  ],
                ),
              )
            : CatchChoiceTile(
                key: ValueKey<String>('event_success.room.unit.${unit.id}'),
                variant: CatchChoiceTileVariant.tile,
                title: unit.label,
                // The reason shows as text, not a tooltip: tablets have no hover.
                subtitle: invalid ? reason ?? occupants : occupants,
                meta: _occupancyLabel(context, unit, assignments),
                selected: selectedDestination,
                format: format,
                emphasis: alert
                    ? CatchChoiceTileEmphasis.attention
                    : assignments.isEmpty
                    ? CatchChoiceTileEmphasis.vacant
                    : CatchChoiceTileEmphasis.regular,
                onTap: onTap,
              ),
      );
      final pending = _waits;
      tiles.add(
        !attendeeSelected || !widget.interactive
            ? tile
            : DragTarget<String>(
                onWillAcceptWithDetails: (_) =>
                    !pending && destination?.valid == true,
                onAcceptWithDetails: (_) =>
                    unawaited(_applyDestination(unit.id)),
                builder: (context, candidateData, rejectedData) => tile,
              ),
      );
    }
    // The units as system choice tiles in reading order: two a row on a
    // compact width, three on a medium one and four on an expanded one,
    // read from the map's own width. Each row shares the width equally;
    // the tiles size to their content.
    final grid = CatchViewport.box(
      builder: (context, viewport) {
        final columns = switch (viewport.sizeClass) {
          CatchWindowSize.compact => 2,
          CatchWindowSize.medium => 3,
          CatchWindowSize.expanded => 4,
        };
        return CatchStack(
          children: [
            for (var start = 0; start < tiles.length; start += columns)
              CatchStack.gridLine(
                children: [
                  for (var index = start; index < start + columns; index++)
                    // An empty share keeps a short last row's tiles the
                    // width of the rows above.
                    index < tiles.length
                        ? tiles[index]
                        : const SizedBox.shrink(),
                ],
              ),
          ],
        );
      },
    );
    // Before the host confirms anyone, nobody stands out.
    final confirming = widget.assignments.any(
      (assignment) => assignment.confirmedLayoutUnitId != null,
    );
    Widget content(bool canDrag) => CatchStack(
      gap: CatchStackGap.section,
      children: [
        if (widget.interactive && _error != null)
          CatchLocalizedErrorBanner(
            _error!,
            title: context.l10n.eventSuccessRoomMapPlacesFailed,
            context: AppErrorContext.event,
          ),
        if (widget.interactive)
          for (final assignment in widget.assignments)
            if (_unsaved[assignment.uid] case final error?)
              CatchLocalizedErrorBanner(
                error,
                title: context.l10n.eventSuccessRoomMapMoveFailed(
                  name:
                      profileByUid[assignment.uid]?.name ??
                      assignment.displayTitle,
                ),
                context: AppErrorContext.event,
              ),
        if (widget.interactive && _selected != null)
          _EventSuccessSelectedPlacementCard(
            assignment: _selected!,
            profile: profileByUid[_selected!.uid],
            currentUnit: unitById(_selected!.layoutUnitId),
            destinationUnit: unitById(_destinationUnitId),
            scope: _scope,
            pending: _waits,
            needsAttention: widget.exclusionAlertUids.contains(_selected!.uid),
            onScopeChanged: (scope) => setState(() {
              _scope = scope;
              _choseScope = true;
            }),
            onMove: _destinationUnitId == null
                ? null
                : () => unawaited(_applyDestination(_destinationUnitId!)),
            onConfirm: widget.onConfirmPosition == null
                ? null
                : () {
                    final selected = _selected!;
                    final confirm = widget.onConfirmPosition!;
                    return _run(
                      selected.uid,
                      () => confirm(selected),
                      key: 'confirm:${selected.uid}',
                    );
                  },
            onRelease: widget.onReleasePinned == null
                ? null
                : () {
                    final selected = _selected!;
                    final release = widget.onReleasePinned!;
                    return _run(
                      selected.uid,
                      () => release(selected),
                      key: 'release:${selected.uid}',
                    );
                  },
          ),
        if (widget.showHeader)
          CatchSection(
            title: context.l10n.eventSuccessRoomMapTitle,
            // The tiles bring their own boxes.
            dividers: CatchSectionPlacement.none,
            children: [grid],
          )
        else
          grid,
        if (widget.interactive) ...[
          CatchSection(
            title: context.l10n.eventSuccessRoomMapGuests,
            note: context.l10n.eventSuccessRoomMapSelectAttendee,
            children: [
              for (final assignment in widget.assignments)
                EventSuccessAttendeeSpatialRow(
                  assignment: assignment,
                  profile: profileByUid[assignment.uid],
                  unitLabel: unitById(assignment.layoutUnitId)?.label,
                  confirming: confirming,
                  selected: _selected?.uid == assignment.uid,
                  canDrag: canDrag,
                  onSelect: _selectAssignment,
                ),
            ],
          ),
          if (canDrag)
            CatchText(
              context.l10n.eventSuccessRoomMapDragHint,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
        ],
      ],
    );

    return CatchViewport.atWidth(
      breakpoint: ComponentBreakpoints.eventSuccessSpatialDragBreakpoint,
      compactBuilder: (_) => content(false),
      expandedBuilder: (_) => content(true),
    );
  }

  /// Whether the selected guest's card has to wait; another can be picked.
  bool get _waits => _previewing || _saving.contains(_selected?.uid);

  Future<void> _selectAssignment(EventSuccessAssignment assignment) async {
    if (_isDebounced('preview:${assignment.uid}')) return;
    final turn = ++_previewTurn;
    setState(() {
      _selected = assignment;
      _destinations = const [];
      _destinationUnitId = null;
      _scope = EventSuccessSpatialScope.pinned;
      _previewing = true;
      _chosePlace = _choseScope = false;
      _error = null;
    });
    var destinations = const <EventSuccessSpatialDestination>[];
    try {
      // In its turn too: what is free depends on the move being saved.
      await _writes.run(() async {
        if (!mounted || turn != _previewTurn) return;
        destinations = await widget.onPreview!(assignment);
      }, action: ('preview', turn));
      if (!mounted || turn != _previewTurn) return;
      final recommendation = destinations
          .where((destination) => destination.valid)
          .map((destination) => destination.recommendedScope)
          .whereType<EventSuccessSpatialScope>()
          .firstOrNull;
      final recommendedDestination = destinations
          .where((destination) => destination.valid)
          .firstOrNull;
      setState(() {
        _destinations = destinations;
        // A place that turned out not to be free is no choice any more.
        final free = destinations.any(
          (destination) =>
              destination.valid && destination.unitId == _destinationUnitId,
        );
        if (!_chosePlace || !free) {
          _destinationUnitId = recommendedDestination?.unitId;
        }
        if (!_choseScope) {
          _scope = recommendation ?? EventSuccessSpatialScope.pinned;
        }
      });
    } catch (error) {
      if (mounted && turn == _previewTurn) {
        setState(() => _error = error);
      }
    } finally {
      // Someone was picked since: that preview is still coming.
      if (mounted && turn == _previewTurn) {
        setState(() => _previewing = false);
      }
    }
  }

  void _chooseDestination(String unitId) {
    if (_selected == null) return;
    setState(() {
      _destinationUnitId = unitId;
      _chosePlace = true;
    });
  }

  Future<void> _applyDestination(String unitId) async {
    final assignment = _selected;
    final scope = _scope;
    final reassign = widget.onReassign!;
    if (assignment == null) return;
    await _run(
      assignment.uid,
      () => reassign(assignment, unitId, scope),
      key: 'reassign:${assignment.uid}:$unitId:${scope.name}',
      clearSelection: true,
    );
  }

  /// Saves what was asked for [uid]; one asked for meanwhile waits for its
  /// turn.
  Future<void> _run(
    String uid,
    Future<void> Function() action, {
    required String key,
    bool clearSelection = false,
  }) async {
    if (_isDebounced(key)) return;
    setState(() {
      _saving.add(uid);
      _unsaved.remove(uid);
    });
    try {
      await _writes.run(action, action: key);
      if (mounted && clearSelection && _selected?.uid == uid) {
        setState(() {
          _selected = null;
          _previewing = false;
          _destinations = const [];
          _destinationUnitId = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _unsaved[uid] = error);
    } finally {
      if (mounted) setState(() => _saving.remove(uid));
    }
  }

  bool _isDebounced(String key) {
    final now = DateTime.now();
    final lastAt = _lastActionAt;
    if (_lastActionKey == key &&
        lastAt != null &&
        now.difference(lastAt) < CatchMotion.eventSuccessActionDebounce) {
      return true;
    }
    _lastActionKey = key;
    _lastActionAt = now;
    return false;
  }
}

class _EventSuccessSelectedPlacementCard extends StatelessWidget {
  const _EventSuccessSelectedPlacementCard({
    required this.assignment,
    required this.profile,
    required this.currentUnit,
    required this.destinationUnit,
    required this.scope,
    required this.pending,
    required this.needsAttention,
    required this.onScopeChanged,
    required this.onMove,
    required this.onConfirm,
    required this.onRelease,
  });

  final EventSuccessAssignment assignment;
  final PublicProfile? profile;
  final EventSuccessLayoutUnit? currentUnit;
  final EventSuccessLayoutUnit? destinationUnit;
  final EventSuccessSpatialScope scope;
  final bool pending;
  final bool needsAttention;
  final ValueChanged<EventSuccessSpatialScope> onScopeChanged;
  final VoidCallback? onMove;
  final Future<void> Function()? onConfirm;
  final Future<void> Function()? onRelease;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final confirmed =
        assignment.layoutUnitId != null &&
        assignment.confirmedLayoutUnitId == assignment.layoutUnitId;
    final currentLabel =
        currentUnit?.label ?? context.l10n.eventSuccessRoomMapNotPlaced;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    final secondaryActions = <CatchActionMenuItem<_PlacementSecondaryAction>>[
      if (assignment.layoutUnitId != null && !confirmed && onConfirm != null)
        CatchActionMenuItem(
          value: _PlacementSecondaryAction.confirm,
          label: context.l10n.eventSuccessRoomMapConfirmPosition,
          icon: CatchIcons.success,
        ),
      if (onRelease != null)
        CatchActionMenuItem(
          value: _PlacementSecondaryAction.release,
          label: context.l10n.eventSuccessRoomMapReleasePinned,
          icon: CatchIcons.unlocked,
        ),
    ];
    final identity = Row(
      children: [
        CatchAvatar(
          size: CatchLayout.avatarIdentityExtent,
          name: profile?.name ?? assignment.displayTitle,
          imageUrl: profile?.primaryPhotoThumbnailUrl,
          borderWidth: CatchStroke.hairline,
          borderColor: needsAttention ? t.warning : t.line2,
        ),
        gapW12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CatchText(
                profile?.name ?? assignment.displayTitle,
                variant: CatchTextVariant.titleBar,
                tone: CatchTextTone.primary,
              ),
              gapH4,
              CatchBadge(
                label: needsAttention
                    ? context.l10n.eventSuccessRoomMapNeedsAttention
                    : confirmed
                    ? context.l10n.eventSuccessRoomMapConfirmedShort
                    : currentUnit == null
                    ? context.l10n.eventSuccessRoomMapNotPlaced
                    : context.l10n.eventSuccessRoomMapAssigned,
                tone: needsAttention || currentUnit == null
                    ? CatchBadgeTone.warning
                    : confirmed
                    ? CatchBadgeTone.success
                    : CatchBadgeTone.neutral,
              ),
              gapH4,
              CatchText(
                context.l10n.eventSuccessRoomMapCurrentPosition(
                  unitLabel: currentLabel,
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ),
      ],
    );
    final move = CatchButton(
      label: destinationUnit == null
          ? context.l10n.eventSuccessRoomMapChooseDestinationShort
          : context.l10n.eventSuccessRoomMapMoveToUnit(
              unitLabel: destinationUnit!.label,
            ),
      status: (pending) ? CatchButtonStatus.loading : CatchButtonStatus.idle,
      onPressed: onMove,
      fullWidth: true,
    );
    final stackedHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [identity, gapH12, move],
    );
    // The badge carries the attention, confirmed or assigned state.
    return CatchSurface(
      padding: CatchSurfacePadding.sm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatchViewport.atWidth(
            breakpoint: ComponentBreakpoints
                .eventSuccessSelectedPlacementInlineBreakpoint,
            compactBuilder: (_) => stackedHeader,
            expandedBuilder: (_) => largeText
                ? stackedHeader
                : Row(
                    children: [
                      Expanded(flex: 4, child: identity),
                      gapW12,
                      Expanded(flex: 3, child: move),
                    ],
                  ),
          ),
          gapH8,
          Row(
            children: [
              Expanded(
                child: CatchPageTabBar<EventSuccessSpatialScope>.segmented(
                  options: [
                    CatchOption(
                      value: EventSuccessSpatialScope.thisRound,
                      label:
                          context.l10n.eventSuccessRoomMapScopeThisRoundShort,
                    ),
                    CatchOption(
                      value: EventSuccessSpatialScope.pinned,
                      label: context.l10n.eventSuccessRoomMapScopePinnedShort,
                    ),
                  ],
                  selected: scope,
                  onChanged: onScopeChanged,
                ),
              ),
              if (secondaryActions.isNotEmpty) ...[
                gapW8,
                CatchActionMenu<_PlacementSecondaryAction>(
                  items: secondaryActions,
                  tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
                  onSelected: (action) {
                    switch (action) {
                      case _PlacementSecondaryAction.confirm:
                        unawaited(onConfirm!());
                      case _PlacementSecondaryAction.release:
                        unawaited(onRelease!());
                    }
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

enum _PlacementSecondaryAction { confirm, release }

int _compareReadingOrder(
  EventSuccessLayoutUnit left,
  EventSuccessLayoutUnit right,
) {
  final byRow = left.gridY.compareTo(right.gridY);
  if (byRow != 0) return byRow;
  final byColumn = left.gridX.compareTo(right.gridX);
  if (byColumn != 0) return byColumn;
  return left.order.compareTo(right.order);
}

/// How many occupants a unit tile names before it counts the rest.
const _namedOccupants = 2;

/// The unit's occupants compactly, "Rhea, Dev +2": first names from their
/// public profiles, or the assignment's own title when no profile is loaded.
/// Null for an empty unit.
String? _occupantSummary(
  BuildContext context,
  List<EventSuccessAssignment> assignments,
  Map<String, PublicProfile> profileByUid,
) {
  if (assignments.isEmpty) return null;
  final ordered = [...assignments]
    ..sort((left, right) => left.uid.compareTo(right.uid));
  final names = [
    for (final assignment in ordered)
      _firstName(profileByUid[assignment.uid]?.name) ?? assignment.displayTitle,
  ];
  final named = names.take(_namedOccupants).join(', ');
  final more = names.length - _namedOccupants;
  return more > 0
      ? context.l10n.eventSuccessRoomMapUnitOccupantsMore(
          names: named,
          count: more,
        )
      : named;
}

String? _firstName(String? name) {
  final first = name?.trim().split(RegExp(r'\s+')).first;
  return first == null || first.isEmpty ? null : first;
}

/// How full the unit is, "3 of 4", and how many of its attendees the Host
/// has confirmed are there: the seat rings used to show that per seat.
String _occupancyLabel(
  BuildContext context,
  EventSuccessLayoutUnit unit,
  List<EventSuccessAssignment> assignments,
) {
  final confirmed = assignments
      .where((assignment) => assignment.confirmedLayoutUnitId == unit.id)
      .length;
  return confirmed == 0
      ? context.l10n.eventSuccessRoomMapUnitOccupancy(
          occupied: assignments.length,
          capacity: unit.capacity,
        )
      : context.l10n.eventSuccessRoomMapUnitOccupancyConfirmed(
          occupied: assignments.length,
          capacity: unit.capacity,
          confirmed: confirmed,
        );
}

String _reasonLabel(
  BuildContext context,
  EventSuccessSpatialDestinationReason reason,
) => switch (reason) {
  EventSuccessSpatialDestinationReason.capacity =>
    context.l10n.eventSuccessRoomMapReasonCapacity,
  EventSuccessSpatialDestinationReason.safetyKeepApart =>
    context.l10n.eventSuccessRoomMapReasonSafety,
  EventSuccessSpatialDestinationReason.declaredConstraint =>
    context.l10n.eventSuccessRoomMapReasonConstraint,
};
