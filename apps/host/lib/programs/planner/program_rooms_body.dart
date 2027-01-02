import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where on the rooms page something was pressed, so what went wrong stands
/// there until the next try.
enum HostProgramRoomsPart { blocks, waiting, links }

/// A guest who could not be placed, in which held rooms, and why.
typedef HostProgramNotPlaced = ({
  String guestId,
  String name,
  String roomBlockId,
  String message,
});

/// Rooms as a list beside its detail. The list: three numbers, the hotel, the
/// guests waiting for a room, the rooms held, and the stay planner for those
/// allowed to plan room sharing. The detail: each group of held rooms with who
/// is in them, and, for the waiting guest picked, where to put them.
class HostProgramRoomsBody extends StatelessWidget {
  const HostProgramRoomsBody({
    super.key,
    required this.state,
    required this.selectedGuestId,
    required this.onBack,
    required this.onHotel,
    required this.onSelectGuest,
    required this.onPlace,
    required this.onSuggestAll,
    required this.onHotelDetails,
    required this.onOpenGuest,
    required this.onRetry,
    this.onPlanStays,
    this.onEditBlock,
    this.onShareHampers,
    this.placing = const {},
    this.placingEveryone = false,
    this.failure,
    this.notPlaced = const [],
  });

  /// Adds rooms held at the hotel (null) or changes a block; null hides both
  /// (the account cannot change rooms).
  final ValueChanged<ProgramRoomBlock?>? onEditBlock;

  /// Sends the porters their welcome hamper list; null hides it.
  final VoidCallback? onShareHampers;

  /// Opens the stay planner; null hides it (the account cannot plan stays).
  final VoidCallback? onPlanStays;

  /// Opens a placed guest's household.
  final ValueChanged<String> onOpenGuest;

  final HostProgramRoomsState state;

  /// The waiting guest who is being given a room.
  final String? selectedGuestId;
  final VoidCallback onBack;
  final ValueChanged<String> onHotel;

  /// Picks a waiting guest, or leaves the one picked (null).
  final ValueChanged<ProgramUnplacedGuest?> onSelectGuest;

  /// Places the selected guest in a room block.
  final ValueChanged<ProgramRoomBlock> onPlace;
  final VoidCallback onSuggestAll;
  final VoidCallback onHotelDetails;
  final VoidCallback onRetry;

  /// The guests who are being placed, each with their block.
  final Map<String, String> placing;

  /// Place them was pressed, and not everyone is through.
  final bool placingEveryone;
  final ({HostProgramRoomsPart part, String message})? failure;

  /// Each said at the rooms while the guest's page is open, and with their name
  /// over the waiting guests while it is not.
  final List<HostProgramNotPlaced> notPlaced;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = this.state.status == HostProgramStatus.ready;
    final state = ready ? this.state : hostProgramRoomsSample;
    final hotel = state.hotels
        .where((hotel) => hotel.hotelId == state.hotelId)
        .firstOrNull;
    final guest = state.waiting
        .where((guest) => guest.guestId == selectedGuestId)
        .firstOrNull;
    final takingTo = placing[guest?.guestId];
    final blocksFailure = switch (failure) {
      (part: HostProgramRoomsPart.blocks, :final message) => CatchNotice.inline(
        tone: CatchNoticeTone.danger,
        body: message,
      ),
      _ => null,
    };
    final suggested = state.suggested.length;
    final links = failure?.part == HostProgramRoomsPart.links;
    final list = CatchDataBody<HostProgramRoomsState>(
      data: switch (this.state.status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready => CatchData.ready(state),
        HostProgramStatus.loading => const CatchData.loading(),
      },
      sample: hostProgramRoomsSample,
      // Back works while the rooms load and once they have failed.
      header: CatchPaneHeader(
        title: l10n.hostProgramRoomsTitle,
        back: CatchTopBarBack(
          label: l10n.hostProgramBackToProgram,
          onPressed: onBack,
        ),
      ),
      sectionsBuilder: (_) => [
        if (hotel == null)
          CatchEmptyState(
            icon: CatchIcons.hotel,
            title: l10n.hostProgramRoomsNoHotel,
          )
        else ...[
          CatchMetricSection(
            children: [
              CatchMetricTile.stat(
                label: l10n.hostProgramRoomsHeld,
                value: '${state.held}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramRoomsPlacedStat,
                value: '${state.placed}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramRoomsWaiting,
                value: '${state.waiting.length}',
              ),
            ],
          ),
          if (state.hotels.length > 1)
            CatchRail(
              label: l10n.hostProgramRoomsHotels,
              children: [
                for (final option in state.hotels)
                  CatchChip.selectable(
                    label: option.name,
                    selected: option.hotelId == hotel.hotelId,
                    onChanged: (_) => onHotel(option.hotelId),
                  ),
              ],
            ),
          CatchSection(
            title: l10n.hostProgramRoomsWaitingTitle,
            empty: l10n.hostProgramRoomsWaitingEmpty,
            footer: state.waiting.isEmpty
                ? null
                : CatchText(
                    l10n.hostProgramRoomsHowTo,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              if (failure case (
                part: HostProgramRoomsPart.waiting,
                :final message,
              ))
                CatchNotice.inline(tone: CatchNoticeTone.danger, body: message),
              for (final left in notPlaced)
                if (left.guestId != guest?.guestId)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    title: l10n.hostProgramRoomsNotPlaced(name: left.name),
                    body: left.message,
                  ),
              if (suggested > 0)
                CatchTaskRow.action(
                  title: l10n.hostProgramRoomsSuggestionBody(count: suggested),
                  action: CatchRowEndAction(
                    key: const ValueKey<String>('host-programme-rooms-suggest'),
                    label: l10n.hostProgramRoomsPlaceThem,
                    busy: placingEveryone,
                    onPressed: onSuggestAll,
                  ),
                ),
              for (final waiting in state.waiting)
                CatchPersonRow(
                  key: ValueKey<String>(
                    'host-programme-waiting-${waiting.guestId}',
                  ),
                  name: waiting.displayName,
                  support: state.block(waiting.suggestedRoomBlockId)?.label,
                  selected: waiting.guestId == selectedGuestId,
                  onTap: () => onSelectGuest(
                    waiting.guestId == selectedGuestId ? null : waiting,
                  ),
                ),
            ],
          ),
          // Here rather than beside the rooms, which a phone shows only once a
          // waiting guest is picked.
          if (onEditBlock case final edit?)
            CatchSection(
              title: l10n.hostProgramRoomsHeld,
              action: CatchSectionAction(
                label: l10n.hostProgramRoomBlockNew,
                onPressed: () => edit(null),
              ),
              empty: l10n.hostProgramRoomsNoBlocks,
              children: [
                ?blocksFailure,
                for (final block in state.blocks)
                  // Without its revision a save would be refused.
                  if (block.revision == null)
                    CatchFactRow(
                      label: block.label,
                      value: l10n.hostProgramRoomsBlockNote(
                        placed: block.assignedCount,
                        total: block.totalRooms,
                      ),
                    )
                  else
                    CatchLinkRow(
                      key: ValueKey<String>(
                        'host-program-rooms-edit-${block.roomBlockId}',
                      ),
                      title: block.label,
                      support: l10n.hostProgramRoomsBlockNote(
                        placed: block.assignedCount,
                        total: block.totalRooms,
                      ),
                      onTap: () => edit(block),
                    ),
              ],
            ),
        ],
        if (hotel != null || onPlanStays != null)
          CatchSection(
            children: [
              if (links)
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: failure!.message,
                ),
              if (hotel != null)
                CatchLinkRow(
                  key: const ValueKey<String>(
                    'host-program-rooms-hotel-details',
                  ),
                  title: l10n.hostProgramRoomsHotelDetails,
                  onTap: onHotelDetails,
                ),
              if (hotel != null)
                if (onShareHampers case final share?)
                  CatchLinkRow(
                    key: const ValueKey<String>('host-program-rooms-hampers'),
                    title: l10n.hostProgramRoomsHampers,
                    support: l10n.hostProgramRoomsHampersBody,
                    onTap: share,
                  ),
              if (onPlanStays case final plan?)
                CatchLinkRow(
                  key: const ValueKey<String>(
                    'host-programme-rooms-stay-planner',
                  ),
                  title: l10n.hostProgramLodgingTitle,
                  support: l10n.hostProgramLodgingSubtitle,
                  onTap: plan,
                ),
            ],
          ),
      ],
    );
    final detail = CatchPageBody.sections([
      if (hotel != null) ...[
        CatchPaneHeader(
          // On a phone the whole name has to fit beside Back.
          title: guest?.displayName ?? hotel.name,
          back: guest == null
              ? null
              : CatchTopBarBack(
                  label: l10n.hostProgramRoomsTitle,
                  onPressed: () => onSelectGuest(null),
                ),
        ),
        if (state.blocks.isEmpty) ?blocksFailure,
        if (state.blocks.isEmpty)
          CatchEmptyState(
            icon: CatchIcons.hotel,
            title: l10n.hostProgramRoomsNoBlocks,
            actions: [
              if (onEditBlock case final edit?)
                CatchButton(
                  key: const ValueKey<String>('host-program-rooms-first'),
                  label: l10n.hostProgramRoomBlockNew,
                  onPressed: () => edit(null),
                ),
            ],
          ),
        for (final block in state.blocks)
          CatchSection(
            key: ValueKey<String>('host-programme-block-${block.roomBlockId}'),
            title: block.label,
            kicker: block.roomType,
            note: l10n.hostProgramRoomsBlockNote(
              placed: block.assignedCount,
              total: block.totalRooms,
            ),
            children: [
              for (final left in notPlaced)
                if (left.guestId == guest?.guestId &&
                    left.roomBlockId == block.roomBlockId)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: left.message,
                  ),
              CatchFactRow(
                key: ValueKey<String>(
                  'host-programme-free-${block.roomBlockId}',
                ),
                label: l10n.hostProgramRoomsFree,
                value: '${block.remainingRooms}',
                action: guest == null || block.remainingRooms < 1
                    ? null
                    : CatchRowEndAction(
                        label: l10n.hostProgramRoomsPlaceHere,
                        busy: takingTo == block.roomBlockId,
                        // One guest goes to one place at a time.
                        onPressed:
                            takingTo != null && takingTo != block.roomBlockId
                            ? null
                            : () => onPlace(block),
                      ),
              ),
              for (final stay in state.staysIn(block))
                CatchPersonRow(
                  key: ValueKey<String>('host-programme-stay-${stay.stayId}'),
                  name: stay.guestDisplayName,
                  support: [
                    if (stay.roomLabel case final room?)
                      l10n.hostProgramIdsRoom(room: room),
                    if (stay.status == ProgramStayStatus.checkedIn)
                      l10n.hostStaffHotelStatCheckedIn,
                  ].join(' · '),
                  onTap: () => onOpenGuest(stay.guestId),
                ),
            ],
          ),
      ],
    ]);
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: guest != null,
      children: [
        CatchPane(child: list),
        // A page with no hotel, or that failed, has nothing beside its message.
        if (ready && hotel != null)
          CatchPane(child: detail)
        else if (this.state.status == HostProgramStatus.loading)
          const SizedBox.shrink(),
      ],
    );
  }
}
