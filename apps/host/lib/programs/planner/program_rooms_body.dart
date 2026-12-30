import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Rooms as a list beside its detail. The list: the pane header, three
/// numbers, the hotels, the guests waiting for a room, and the stay
/// planner for those allowed to plan room sharing. The detail: the
/// hotel with Suggest for all, the block meter, each room block as a grid
/// of rooms, and the suggestion notice.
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
    this.onAddHotel,
    this.onPlanStays,
    this.onEditBlock,
    this.onShareHampers,
    this.busy = false,
  });

  /// Adds the first hotel; null when the account cannot change the program.
  final VoidCallback? onAddHotel;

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

  /// The waiting guest a room tap places.
  final String? selectedGuestId;
  final VoidCallback onBack;
  final ValueChanged<String> onHotel;
  final ValueChanged<ProgramUnplacedGuest> onSelectGuest;

  /// Places the selected guest in a room block.
  final ValueChanged<ProgramRoomBlock> onPlace;
  final VoidCallback onSuggestAll;
  final VoidCallback onHotelDetails;
  final VoidCallback onRetry;

  /// A placement is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hotelId = state.hotelId;
    final hotel = state.hotels.where((h) => h.hotelId == hotelId).firstOrNull;
    final status = state.status;
    final ready = status == HostProgramStatus.ready;
    final wide = CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
    final picked = state.waiting
        .where((guest) => guest.guestId == selectedGuestId)
        .firstOrNull;
    // A phone shows the rooms in place of the list, so they lead back to it.
    final toList = wide || picked == null
        ? null
        : CatchTopBarBack(
            label: l10n.hostProgramRoomsTitle,
            onPressed: () => onSelectGuest(picked),
          );
    final list = CatchPane(
      child: CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        // A pane keeps the narrow gutters a phone page has.
        padding: wide ? CatchInsets.pageBody : null,
        body: status == HostProgramStatus.error
            ? CatchLocalizedErrorState(
                state.error ?? state.program.error ?? status,
                title: l10n.loadFailedRooms,
                onRetry: onRetry,
              )
            : ready && hotel == null
            ? CatchEmptyState.because(switch (onAddHotel) {
                null => CatchEmptyReason.fillsItself(
                  title: l10n.emptyTravelHotelsTitle,
                ),
                final add => CatchEmptyReason.needsFirst(
                  title: l10n.emptyTravelDeparturesNoHotelYetTitle,
                  message: l10n.emptyRoomsNoHotelYetBody,
                  action: CatchEmptyAction(
                    key: const ValueKey<String>(
                      'host-programme-rooms-add-hotel',
                    ),
                    label: l10n.emptyTravelDeparturesNoHotelYetAction,
                    onPressed: add,
                  ),
                ),
              }, icon: CatchIcons.hotel)
            : null,
        children: [
          CatchPaneHeader(
            title: l10n.hostProgramRoomsTitle,
            back: CatchTopBarBack(
              label: l10n.hostProgramBackToProgram,
              onPressed: onBack,
            ),
            trailing: hotel == null
                ? null
                : CatchButton(
                    label: l10n.hostProgramRoomsHotelDetails,
                    variant: CatchButtonVariant.secondary,
                    size: CatchButtonSize.sm,
                    onPressed: onHotelDetails,
                  ),
          ),
          if (status == HostProgramStatus.loading && hotel == null)
            const CatchSkeleton.page(CatchSkeletonBlock.detail),
          if (hotel != null) ...[
            if (ready)
              CatchStack(
                direction: CatchStackDirection.row,
                equal: true,
                minShare: 96,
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
              CatchPageTabBar<String>.segmented(
                selected: hotel.hotelId,
                label: l10n.hostProgramRoomsHotels,
                size: CatchPageTabBarSize.sm,
                onChanged: onHotel,
                options: [
                  for (final option in state.hotels)
                    CatchOption<String>(
                      value: option.hotelId,
                      label: option.name,
                    ),
                ],
              ),
            if (status == HostProgramStatus.loading)
              const CatchSkeleton.page(CatchSkeletonBlock.detail),
          ],
          if (ready && hotel != null) ...[
            // Here rather than beside the rooms, which a phone shows only
            // once a waiting guest is picked. A wide screen says there are
            // none in the pane beside this one.
            if (onEditBlock case final edit?
                when !wide || state.blocks.isNotEmpty)
              CatchSection(
                title: l10n.hostProgramRoomsHeld,
                action: state.blocks.isEmpty
                    ? null
                    : CatchSectionAction(
                        label: l10n.hostProgramAdd,
                        onPressed: () => edit(null),
                      ),
                whenEmpty: CatchEmptyReason.firstUse(
                  title: l10n.emptyRoomsBoardTitle,
                  action: CatchEmptyAction(
                    key: const ValueKey<String>('host-program-rooms-add'),
                    label: l10n.hostProgramRoomBlockNew,
                    onPressed: () => edit(null),
                  ),
                ),
                children: [
                  for (final block in state.blocks)
                    CatchIndexRow(
                      key: ValueKey<String>(
                        'host-program-rooms-edit-${block.roomBlockId}',
                      ),
                      title: block.label,
                      subtitle: l10n.hostProgramRoomsBlockNote(
                        placed: block.assignedCount,
                        total: block.totalRooms,
                      ),
                      // Without its revision a save would be refused.
                      end: block.revision == null
                          ? const CatchRowEnd.none()
                          : const CatchRowEnd.opens(),
                      onTap: block.revision == null ? null : () => edit(block),
                    ),
                ],
              ),
            CatchSection(
              title: l10n.hostProgramRoomsWaitingTitle,
              // Nobody waiting is good news only once somebody stays here.
              whenEmpty: state.hasStays
                  ? CatchEmptyReason.allClear(
                      title: l10n.emptyRoomsWaitingForARoomTitle,
                    )
                  : CatchEmptyReason.fillsItself(
                      title: l10n.emptyRoomsNobodyStayingTitle,
                    ),
              children: [
                for (final guest in state.waiting)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-waiting-${guest.guestId}',
                    ),
                    title: guest.displayName,
                    subtitle: state.block(guest.suggestedRoomBlockId)?.label,
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.sm,
                      name: guest.displayName,
                    ),
                    selected: guest.guestId == selectedGuestId,
                    onTap: () => onSelectGuest(guest),
                    end: const CatchRowEnd.opens(),
                  ),
              ],
            ),
            // How to place a guest, while there is one to place.
            if (state.waiting.isNotEmpty)
              CatchNotice.inline(
                tone: CatchNoticeTone.neutral,
                icon: CatchIcons.info,
                body: l10n.hostProgramRoomsHowTo,
              ),
          ],
          if (ready &&
              hotel != null &&
              (onPlanStays != null || onShareHampers != null))
            CatchSection(
              children: [
                if (onShareHampers case final share?)
                  CatchIndexRow(
                    key: const ValueKey<String>('host-program-rooms-hampers'),
                    icon: CatchIcons.share,
                    title: l10n.hostProgramRoomsHampers,
                    subtitle: l10n.hostProgramRoomsHampersBody,
                    end: const CatchRowEnd.opens(),
                    onTap: share,
                  ),
                if (onPlanStays case final plan?)
                  CatchIndexRow(
                    key: const ValueKey<String>(
                      'host-programme-rooms-stay-planner',
                    ),
                    icon: CatchIcons.hotel,
                    title: l10n.hostProgramLodgingTitle,
                    subtitle: l10n.hostProgramLodgingSubtitle,
                    end: const CatchRowEnd.opens(),
                    onTap: plan,
                  ),
              ],
            ),
        ],
      ),
    );
    final detail = CatchPane(
      child: state.blocks.isEmpty && ready && hotel != null
          ? CatchPageBody.screen(
              padding: wide ? CatchInsets.pageBody : null,
              gap: CatchPageBodyGap.tight,
              body: CatchEmptyState.because(switch (onEditBlock) {
                null => CatchEmptyReason.fillsItself(
                  title: l10n.emptyRoomsBoardTitle,
                ),
                final edit => CatchEmptyReason.firstUse(
                  title: l10n.emptyRoomsBoardTitle,
                  message: l10n.emptyRoomsBoardBody,
                  action: CatchEmptyAction(
                    key: const ValueKey<String>('host-program-rooms-first'),
                    label: l10n.hostProgramRoomBlockNew,
                    onPressed: () => edit(null),
                  ),
                ),
              }, icon: CatchIcons.hotel),
              children: [
                CatchPaneHeader(
                  title: hotel.name,
                  kicker: l10n.hostProgramSetupHotel,
                  back: toList,
                ),
              ],
            )
          : CatchPageBody(
              child: hotel == null || !ready
                  // Nothing to show beside a page that has nothing yet.
                  ? const CatchStack(children: [])
                  : _HostProgramRoomsDetail(
                      state: state,
                      hotel: hotel,
                      back: toList,
                      placing: selectedGuestId != null && !busy,
                      busy: busy,
                      onPlace: onPlace,
                      onSuggestAll: onSuggestAll,
                      onOpenGuest: onOpenGuest,
                    ),
            ),
    );
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: selectedGuestId != null,
      children: [list, detail],
    );
  }
}

class _HostProgramRoomsDetail extends StatelessWidget {
  const _HostProgramRoomsDetail({
    required this.state,
    required this.hotel,
    required this.back,
    required this.placing,
    required this.busy,
    required this.onPlace,
    required this.onSuggestAll,
    required this.onOpenGuest,
  });

  final ValueChanged<String> onOpenGuest;

  final HostProgramRoomsState state;
  final ProgramHotel hotel;

  /// Leads back to the list on a phone.
  final CatchTopBarBack? back;

  /// A waiting guest is selected, so a block tap places them.
  final bool placing;
  final bool busy;
  final ValueChanged<ProgramRoomBlock> onPlace;
  final VoidCallback onSuggestAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final suggested = state.suggested;
    final held = state.held;
    return CatchStack(
      gap: CatchStackGap.g28,
      children: [
        CatchPaneHeader(
          title: hotel.name,
          kicker: l10n.hostProgramSetupHotel,
          back: back,
          trailing: suggested.isEmpty
              ? null
              : CatchButton(
                  key: const ValueKey<String>('host-programme-rooms-suggest'),
                  label: l10n.hostProgramRoomsSuggestAll(
                    count: suggested.length,
                  ),
                  leading: CatchIcon(CatchIcons.magic),
                  size: CatchButtonSize.sm,
                  onPressed: busy ? null : onSuggestAll,
                ),
        ),
        if (held > 0)
          CatchMeter(
            variant: CatchMeterVariant.stack,
            value: state.placed,
            max: held,
            label: l10n.hostProgramRoomsMeter,
            showLabel: true,
            parts: [
              CatchMeterPart(
                label: l10n.hostProgramRoomsPlacedStat,
                value: state.placed,
              ),
              CatchMeterPart(
                label: l10n.hostProgramRoomsFree,
                value: held - state.placed < 0 ? 0 : held - state.placed,
                color: CatchMeterPartColor.muted,
              ),
            ],
          ),
        for (final block in state.blocks)
          _HostProgramRoomBlock(
            key: ValueKey<String>('host-programme-block-${block.roomBlockId}'),
            state: state,
            block: block,
            onPlace: placing && block.remainingRooms > 0
                ? () => onPlace(block)
                : null,
            onOpenGuest: onOpenGuest,
          ),
        if (suggested.isNotEmpty)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.magic,
            title: l10n.hostProgramRoomsSuggestion,
            body: l10n.hostProgramRoomsSuggestionBody(count: suggested.length),
            action: CatchNoticeAction(
              label: l10n.hostProgramRoomsPlaceThem,
              onPressed: busy ? null : onSuggestAll,
            ),
          ),
      ],
    );
  }
}

/// One room block as a grid: a tile per placed guest and a tile per free
/// room. A free room places the selected guest.
class _HostProgramRoomBlock extends StatelessWidget {
  const _HostProgramRoomBlock({
    super.key,
    required this.state,
    required this.block,
    required this.onPlace,
    required this.onOpenGuest,
  });

  final HostProgramRoomsState state;
  final ProgramRoomBlock block;
  final VoidCallback? onPlace;
  final ValueChanged<String> onOpenGuest;

  static const _perRow = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stays = state.staysIn(block);
    final tiles = <Widget>[
      for (final stay in stays)
        CatchChoiceTile(
          key: ValueKey<String>('host-programme-stay-${stay.stayId}'),
          variant: CatchChoiceTileVariant.tile,
          contractExemption: 'A placed guest in a room block.',
          title: stay.roomLabel ?? stay.guestDisplayName,
          subtitle: stay.roomLabel == null ? null : stay.guestDisplayName,
          meta: stay.status == ProgramStayStatus.checkedIn
              ? l10n.hostProgramRoomsCheckedIn
              : null,
          onTap: () => onOpenGuest(stay.guestId),
        ),
      for (var free = 0; free < block.remainingRooms; free++)
        CatchChoiceTile(
          key: ValueKey<String>(
            'host-programme-free-${block.roomBlockId}-$free',
          ),
          variant: CatchChoiceTileVariant.tile,
          emphasis: onPlace == null
              ? CatchChoiceTileEmphasis.vacant
              : CatchChoiceTileEmphasis.attention,
          contractExemption: 'A free room in a room block.',
          title: l10n.hostProgramRoomsFree,
          onTap: onPlace,
        ),
    ];
    final rows = <Widget>[
      for (var start = 0; start < tiles.length; start += _perRow)
        CatchStack.gridLine(
          gap: CatchStackGap.g8,
          children: [
            for (var index = start; index < start + _perRow; index++)
              if (index < tiles.length)
                tiles[index]
              else
                const SizedBox.shrink(),
          ],
        ),
    ];
    return CatchSection(
      title: block.label,
      kicker: block.roomType,
      note: l10n.hostProgramRoomsBlockNote(
        placed: block.assignedCount,
        total: block.totalRooms,
      ),
      dividers: CatchSectionPlacement.none,
      children: rows,
    );
  }
}
