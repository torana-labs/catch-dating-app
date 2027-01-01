import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_rooms_body.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_travel_commands.dart';
import 'package:catch_host_app/programs/planner/program_web_link.dart';
import 'package:catch_host_app/programs/program_stay_actions_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rooms (RbProgRooms) over a hotel room board: who is in which block and
/// who is still waiting.
///
/// Picking a waiting guest and then a free room runs `upsertProgramStay`
/// with that block; Suggest for all places every waiting guest the board
/// suggests a block for, one stay at a time.
///
/// A program coordinator or the owner also gets the stay planner, which
/// places room-sharing parties through `manageProgramLodging`.
class HostProgramRoomsScreen extends ConsumerStatefulWidget {
  const HostProgramRoomsScreen({
    super.key,
    required this.programId,
    this.initialHotelId,
  });

  final String programId;
  final String? initialHotelId;

  @override
  ConsumerState<HostProgramRoomsScreen> createState() =>
      _HostProgramRoomsScreenState();
}

class _HostProgramRoomsScreenState
    extends ConsumerState<HostProgramRoomsScreen> {
  late String? _hotelId = widget.initialHotelId;
  String? _guestId;

  /// The block a guest is being placed in, or [HostProgramRoomsBody.everyone].
  String? _placing;
  ({HostProgramRoomsPart part, String message})? _failure;

  /// Hears what went wrong at [part], and null as a new try there starts.
  ValueChanged<String?> _failedAt(HostProgramRoomsPart part) => (message) {
    if (!mounted) return;
    setState(() {
      if (message != null) {
        _failure = (part: part, message: message);
      } else if (_failure?.part == part) {
        _failure = null;
      }
    });
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      hostProgramRoomsControllerProvider(widget.programId, _hotelId),
    );
    final access = catchAsyncStateFromAsyncValue(
      ref.watch(programAccessStateProvider(widget.programId)),
    ).value;
    final canPlanStays =
        access?.view?.hasFullReach(access.evaluatedAt) ?? false;
    // Which guest groups a room block can be kept for.
    final groups = canPlanStays
        ? catchAsyncStateFromAsyncValue(
                ref.watch(programGuestGroupListProvider(widget.programId)),
              ).value ??
              const <ProgramGuestGroupRow>[]
        : const <ProgramGuestGroupRow>[];
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen.fixed(
        key: const ValueKey<String>('host-programme-rooms-screen'),
        body: HostProgramRoomsBody(
          state: state,
          selectedGuestId: _guestId,
          placing: _placing,
          failure: _failure,
          onBack: () => hostWorkspaceBack(context),
          onHotel: (hotelId) => setState(() {
            _hotelId = hotelId;
            _guestId = null;
            _failure = null;
          }),
          onSelectGuest: (guest) => setState(() => _guestId = guest?.guestId),
          onPlace: (block) {
            final guestId = _guestId;
            final hotelId = state.hotelId;
            if (guestId == null || hotelId == null) return;
            unawaited(
              _place(hotelId, [
                (guestId, block.roomBlockId),
              ], placing: block.roomBlockId),
            );
          },
          onSuggestAll: () {
            final hotelId = state.hotelId;
            if (hotelId == null) return;
            unawaited(
              _place(hotelId, [
                for (final guest in state.suggested)
                  (guest.guestId, guest.suggestedRoomBlockId!),
              ], placing: HostProgramRoomsBody.everyone),
            );
          },
          onPlanStays: canPlanStays
              ? () => openHostProgramPage(
                  context,
                  widget.programId,
                  HostProgramPage.lodging,
                )
              : null,
          onEditBlock: canPlanStays
              ? (block) {
                  final hotelId = state.hotelId;
                  final program = state.program.program;
                  if (hotelId == null || program == null) return;
                  unawaited(
                    editHostProgramRoomBlock(
                      context,
                      programId: widget.programId,
                      hotelId: hotelId,
                      program: program,
                      groups: groups,
                      block: block,
                      onFailed: _failedAt(HostProgramRoomsPart.blocks),
                    ),
                  );
                }
              : null,
          onShareHampers: canPlanStays
              ? () {
                  final hotel = state.hotels
                      .where((hotel) => hotel.hotelId == state.hotelId)
                      .firstOrNull;
                  if (hotel == null) return;
                  unawaited(
                    shareHostProgramWebLink(
                      context,
                      programId: widget.programId,
                      kind: ProgramWebLinkKind.hamperPorter,
                      subjectId: hotel.hotelId,
                      subject: context.l10n.hostProgramRoomsHampersSubject(
                        hotel: hotel.name,
                      ),
                      failed: context.l10n.hostProgramLinkFailed,
                      onFailed: _failedAt(HostProgramRoomsPart.links),
                    ),
                  );
                }
              : null,
          onHotelDetails: () => openHostProgramPage(
            context,
            widget.programId,
            HostProgramPage.hotel,
            id: state.hotelId,
          ),
          onOpenGuest: (guestId) {
            final householdId = state.program.guests?.guests
                .where((guest) => guest.guestId == guestId)
                .firstOrNull
                ?.householdId;
            if (householdId == null) return;
            openHostProgramPage(
              context,
              widget.programId,
              HostProgramPage.household,
              id: householdId,
            );
          },
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramRoomsReads(widget.programId, state.hotelId)),
        ),
      ),
    );
  }

  /// Places each guest in the block beside them. [placing] is what the page
  /// shows as being saved.
  Future<void> _place(
    String hotelId,
    List<(String, String)> placements, {
    required String placing,
  }) async {
    if (placements.isEmpty || _placing != null) return;
    final failed = _failedAt(
      placing == HostProgramRoomsBody.everyone
          ? HostProgramRoomsPart.waiting
          : HostProgramRoomsPart.hotel,
    );
    failed(null);
    final l10n = context.l10n;
    // Captured before the first write: placing continues, and the board
    // still refreshes, if the screen closes mid-way.
    final logger = ref.read(errorLoggerProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _placing = placing);
    var placed = 0;
    var left = false;
    try {
      for (final (guestId, roomBlockId) in placements) {
        await container
            .read(programStayActionsProvider.notifier)
            .saveStay(
              programId: widget.programId,
              guestId: guestId,
              hotelId: hotelId,
              roomBlockId: roomBlockId,
              status: ProgramStayStatus.held,
            );
        placed++;
      }
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'place a guest in a room');
      left = true;
      failed(
        appErrorMessage(error, l10n: l10n, context: AppErrorContext.event),
      );
    }
    refreshHostProgramRoomsIn(container, widget.programId, hotelId);
    if (!mounted) return;
    setState(() {
      _placing = null;
      // The guest stays picked until they have a room.
      if (!left) _guestId = null;
    });
    if (placed > 0) {
      showCatchNotice(context, l10n.hostProgramRoomsPlaced(count: placed));
    }
  }
}
