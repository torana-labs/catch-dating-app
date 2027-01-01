import 'package:catch_host_app/programs/program_stay_actions_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The hotel desk's room board for one property: routed guests still needing
/// a room, every stay with its room and status, and the rooms held with how
/// many are left, read through a listener. Mutations go through
/// `upsertProgramStay` with the stay revision the board carries; the server
/// re-counts block occupancy inside the transaction, so a stale board can
/// never overbook, and the board shows the result when its view is rewritten.
class ProgramHotelRoomsScreen extends ConsumerStatefulWidget {
  const ProgramHotelRoomsScreen({
    super.key,
    required this.programId,
    required this.hotelId,
  });

  final String programId;
  final String hotelId;

  @override
  ConsumerState<ProgramHotelRoomsScreen> createState() =>
      _ProgramHotelRoomsScreenState();
}

class _ProgramHotelRoomsScreenState
    extends ConsumerState<ProgramHotelRoomsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider = programHotelRoomsProvider(
      widget.programId,
      widget.hotelId,
    );
    final read = catchAsyncStateFromAsyncValue(ref.watch(provider));
    // A board being read again never shows the last one: who may see it can
    // have changed.
    final board = read.isSettledData ? read.value : null;
    final query = _query.trim().toLowerCase();
    bool found(String name, [String? room]) =>
        name.toLowerCase().contains(query) ||
        (room?.toLowerCase().contains(query) ?? false);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('program-hotel-rooms-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          kicker: l10n.programsRoomsSubtitle,
          title: board?.hotelName ?? l10n.programsRoomsTitle,
          back: const CatchTopBarBack(),
        ),
        body: CatchDataBody<ProgramHotelRooms>(
          data: switch (read.error) {
            final error? => catchDataFailed(
              context,
              error,
              failed: l10n.hostProgramPageErrorTitle,
              errorContext: AppErrorContext.event,
              onRetry: () => ref.invalidate(provider),
            ),
            null when board != null => CatchData.ready(board),
            null => const CatchData.loading(),
          },
          sample: _sample,
          sectionsBuilder: (rooms) {
            final labels = {
              for (final block in rooms.roomBlocks)
                block.roomBlockId: block.label,
            };
            final unplaced = rooms.unplacedGuests
                .where((guest) => found(guest.displayName))
                .toList();
            final stays = rooms.stays
                .where((stay) => found(stay.guestDisplayName, stay.roomLabel))
                .toList();
            return [
              if (rooms.stays.length + rooms.unplacedGuests.length > 0)
                CatchSearchField(
                  key: const ValueKey<String>('hotel-rooms-search'),
                  value: _query,
                  placeholder: l10n.programsRoomsSearch,
                  contractExemption:
                      'Filters the loaded board on this phone; never saved.',
                  onChanged: (query) => setState(() => _query = query),
                ),
              if (query.isEmpty || unplaced.isNotEmpty)
                CatchSection(
                  title: l10n.programsRoomsUnplacedTitle,
                  empty: l10n.programsRoomsUnplacedEmpty,
                  children: [
                    for (final guest in unplaced)
                      CatchPersonRow(
                        key: ValueKey(guest.guestId),
                        name: guest.displayName,
                        support: switch (labels[guest.suggestedRoomBlockId]) {
                          final label? => l10n.programsRoomsSuggestedBlock(
                            label: label,
                          ),
                          null => l10n.programsRoomsNoSuggestion,
                        },
                        onTap: () => _open(
                          rooms,
                          guestId: guest.guestId,
                          name: guest.displayName,
                          suggestedRoomBlockId: guest.suggestedRoomBlockId,
                        ),
                      ),
                  ],
                ),
              if (query.isEmpty || stays.isNotEmpty || unplaced.isEmpty)
                CatchSection(
                  title: l10n.programsRoomsStaysTitle,
                  empty: query.isEmpty
                      ? l10n.programsRoomsStaysEmpty
                      : l10n.coreCatchSearchNoMatches,
                  children: [
                    for (final stay in stays)
                      CatchPersonRow(
                        key: ValueKey(stay.stayId),
                        name: stay.guestDisplayName,
                        support: [
                          _place(l10n, stay, labels[stay.roomBlockId]),
                          if (stay.roomReadyAt case final at?)
                            l10n.programsRoomsMarkedReady(
                              time: AppTimeFormatters.time(at),
                            ),
                          if (stay.hotelArrivedAt case final at?)
                            l10n.programsRoomsMarkedArrived(
                              time: AppTimeFormatters.time(at),
                            ),
                        ].join(' · '),
                        value: programStayStatusLabel(l10n, stay.status),
                        onTap: () => _open(
                          rooms,
                          guestId: stay.guestId,
                          name: stay.guestDisplayName,
                          stay: stay,
                        ),
                      ),
                  ],
                ),
              if (query.isEmpty)
                CatchSection(
                  title: l10n.programsRoomsBlocksTitle,
                  empty: l10n.programsRoomsBlocksEmpty,
                  children: [
                    for (final block in rooms.roomBlocks)
                      CatchFactRow(
                        key: ValueKey(block.roomBlockId),
                        label: [block.label, ?block.roomType].join(' · '),
                        value: [
                          l10n.programsRoomsBlockCapacity(
                            remaining: block.remainingRooms,
                            total: block.totalRooms,
                          ),
                          l10n.programsRoomsBlockWindow(
                            checkIn: AppTimeFormatters.monthDayTime(
                              block.startsAt,
                            ),
                            checkOut: AppTimeFormatters.monthDayTime(
                              block.endsAt,
                            ),
                          ),
                          if (block.heldForGroupIds.isNotEmpty)
                            l10n.programsRoomsBlockHeld(
                              count: block.heldForGroupIds.length,
                            ),
                        ].join(' · '),
                      ),
                  ],
                ),
            ];
          },
        ),
      ),
    );
  }

  String _place(AppLocalizations l10n, ProgramStay stay, String? block) {
    final held = block ?? l10n.programsRoomsAdHocBlock;
    return switch (stay.roomLabel) {
      final room? => l10n.programsRoomsStayRoom(room: room, block: held),
      null => held,
    };
  }

  /// The board is a listener and delivers a saved stay itself.
  Future<void> _open(
    ProgramHotelRooms rooms, {
    required String guestId,
    required String name,
    ProgramStay? stay,
    String? suggestedRoomBlockId,
  }) => showCatchBottomSheet<void>(
    context: context,
    builder: (_) => ProgramStaySheet(
      programId: rooms.programId,
      hotelId: rooms.hotelId,
      blocks: rooms.roomBlocks,
      guestId: guestId,
      guestDisplayName: name,
      stay: stay,
      suggestedRoomBlockId: suggestedRoomBlockId,
    ),
  );
}

/// The shape of the board while it loads, never shown as text.
final _sample = ProgramHotelRooms(
  programId: '',
  hotelId: '',
  hotelName: '',
  accessExpiresAt: null,
  generatedAt: DateTime(2026),
  roomBlocks: const [],
  unplacedGuests: const [],
  stays: [
    for (var stay = 0; stay < 6; stay++)
      ProgramStay(
        stayId: '$stay',
        guestId: '$stay',
        guestDisplayName: CatchSkeleton.samplePersonName,
        roomBlockId: null,
        roomLabel: '100',
        status: ProgramStayStatus.confirmed,
        startsAt: DateTime(2026),
        endsAt: DateTime(2026),
        roomReadyAt: null,
        hotelArrivedAt: null,
        revision: 0,
      ),
  ],
);

enum _StayField { roomLabel }

final _stayLimits = <Object, CatchFieldLimits>{
  _StayField.roomLabel: CatchContractConstraints
      .upsertProgramStayCallablePayloadRoomLabel
      .limits
      .whenGiven,
};

/// What the stay sheet can do, so only the pressed button waits.
enum _StayAction { save, roomReady, arrived }

/// Gives one guest a room, or changes their stay: which held rooms, the room
/// number, where the stay stands, and the desk's room-ready and guest-arrived
/// marks.
class ProgramStaySheet extends ConsumerStatefulWidget {
  const ProgramStaySheet({
    super.key,
    required this.programId,
    required this.hotelId,
    required this.blocks,
    required this.guestId,
    required this.guestDisplayName,
    this.stay,
    this.suggestedRoomBlockId,
  });

  final String programId;
  final String hotelId;
  final List<ProgramRoomBlock> blocks;
  final String guestId;
  final String guestDisplayName;

  /// Existing stay when managing; null when assigning a new guest.
  final ProgramStay? stay;

  /// Block the allocation policy suggested for a new stay.
  final String? suggestedRoomBlockId;

  @override
  ConsumerState<ProgramStaySheet> createState() => _ProgramStaySheetState();
}

class _ProgramStaySheetState extends ConsumerState<ProgramStaySheet> {
  late String _room = widget.stay?.roomLabel ?? '';
  late String? _roomBlockId =
      widget.stay?.roomBlockId ?? widget.suggestedRoomBlockId;
  late ProgramStayStatus _status =
      widget.stay?.status ?? ProgramStayStatus.held;
  _StayAction? _running;
  Object? _error;

  Future<void> _run(_StayAction action) async {
    if (_running != null) return;
    setState(() {
      _running = action;
      _error = null;
    });
    final actions = ref.read(programStayActionsProvider.notifier);
    final stay = widget.stay;
    final room = _room.trim();
    try {
      if (action == _StayAction.save) {
        await actions.saveStay(
          programId: widget.programId,
          guestId: widget.guestId,
          hotelId: widget.hotelId,
          stayId: stay?.stayId,
          expectedRevision: stay?.revision,
          roomBlockId: _roomBlockId,
          roomLabel: room.isEmpty ? null : room,
          status: _status,
        );
      } else {
        await actions.markStay(
          programId: widget.programId,
          guestId: widget.guestId,
          hotelId: widget.hotelId,
          stayId: stay!.stayId,
          expectedRevision: stay.revision,
          markRoomReady: action == _StayAction.roomReady,
          markHotelArrived: action == _StayAction.arrived,
        );
      }
      if (mounted) hostWorkspaceDone(context);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  CatchButtonStatus _buttonStatus(_StayAction action) =>
      _running == action ? CatchButtonStatus.loading : CatchButtonStatus.idle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stay = widget.stay;
    // Once the guest has checked in, their room stays theirs.
    final placed = stay?.status == ProgramStayStatus.checkedIn;
    final statuses = stay == null
        ? const [ProgramStayStatus.held, ProgramStayStatus.confirmed]
        : placed
        ? const [ProgramStayStatus.checkedIn, ProgramStayStatus.checkedOut]
        : ProgramStayStatus.values;
    return CatchFormScope(
      limits: _stayLimits,
      child: CatchSheet.sections(
        [
          if (stay != null &&
              (stay.roomReadyAt == null || stay.hotelArrivedAt == null))
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              children: [
                if (stay.roomReadyAt == null)
                  CatchButton(
                    label: l10n.programsRoomsMarkReady,
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    status: _buttonStatus(_StayAction.roomReady),
                    onPressed: () => _run(_StayAction.roomReady),
                  ),
                if (stay.hotelArrivedAt == null)
                  CatchButton(
                    label: l10n.programsRoomsMarkArrived,
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    status: _buttonStatus(_StayAction.arrived),
                    onPressed: () => _run(_StayAction.arrived),
                  ),
              ],
            ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchChoiceField<String>(
                key: const ValueKey<String>('stay-block'),
                label: l10n.programsRoomsBlockLabel,
                placeholder: l10n.programsRoomsAdHocBlock,
                optional: true,
                value: _roomBlockId,
                options: [
                  for (final block in widget.blocks)
                    if (block.remainingRooms > 0 ||
                        block.roomBlockId == stay?.roomBlockId)
                      CatchSelectionMenuItem(
                        value: block.roomBlockId,
                        label: block.label,
                      ),
                ],
                onChanged: placed
                    ? null
                    : (id) => setState(() => _roomBlockId = id),
              ),
              CatchTextField(
                key: const ValueKey<String>('stay-room'),
                field: _StayField.roomLabel,
                label: l10n.programsRoomsRoomLabel,
                optional: true,
                value: _room,
                onChanged: placed
                    ? null
                    : (room) => setState(() => _room = room),
              ),
              CatchChoiceField<ProgramStayStatus>(
                key: const ValueKey<String>('stay-status'),
                label: l10n.programsRoomsStatusLabel,
                value: _status,
                options: [
                  for (final status in statuses)
                    CatchSelectionMenuItem(
                      value: status,
                      label: programStayStatusLabel(l10n, status),
                    ),
                ],
                onChanged: (status) => setState(() => _status = status!),
              ),
            ],
          ),
        ],
        title: widget.guestDisplayName,
        error: switch (_error) {
          final error? => appErrorMessage(error, l10n: l10n),
          null => null,
        },
        primary: CatchDockAction(
          label: stay == null
              ? l10n.programsRoomsAssignConfirm
              : l10n.programsRoomsManageConfirm,
          loading: _running == _StayAction.save,
          onPressed: () => _run(_StayAction.save),
        ),
      ),
    );
  }
}

String programStayStatusLabel(
  AppLocalizations l10n,
  ProgramStayStatus status,
) => switch (status) {
  ProgramStayStatus.held => l10n.programsRoomsStatusHeld,
  ProgramStayStatus.confirmed => l10n.programsRoomsStatusConfirmed,
  ProgramStayStatus.checkedIn => l10n.programsRoomsStatusCheckedIn,
  ProgramStayStatus.checkedOut => l10n.programsRoomsStatusCheckedOut,
  ProgramStayStatus.cancelled => l10n.programsRoomsStatusCancelled,
};
