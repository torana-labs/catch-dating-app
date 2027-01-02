import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_rooms_body.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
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

  /// The guests who are being placed, each with their block. Every guest has a
  /// write of their own, so the next can be placed while the last is saved.
  final _placing = <String, String>{};
  bool _placingEveryone = false;
  ({HostProgramRoomsPart part, String hotelId, String message})? _failure;
  final _notPlaced = <String, HostProgramNotPlaced>{};

  /// Hears what went wrong at [part] of a hotel, and null as a new try there
  /// starts.
  ValueChanged<String?> _failedAt(HostProgramRoomsPart part, String hotelId) =>
      (message) {
        if (!mounted) return;
        setState(() {
          if (message != null) {
            _failure = (part: part, hotelId: hotelId, message: message);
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
          placingEveryone: _placingEveryone,
          failure: switch (_failure) {
            final failure? when failure.hotelId == state.hotelId => (
              part: failure.part,
              message: failure.message,
            ),
            _ => null,
          },
          notPlaced: [..._notPlaced.values],
          onBack: () => hostWorkspaceBack(context),
          onHotel: (hotelId) => setState(() {
            _hotelId = hotelId;
            _guestId = null;
          }),
          onSelectGuest: (guest) => setState(() => _guestId = guest?.guestId),
          onPlace: (block) {
            final guestId = _guestId;
            final hotelId = state.hotelId;
            if (guestId == null || hotelId == null) return;
            unawaited(
              _place(hotelId, [
                (guestId, block.roomBlockId),
              ], name: _nameOf(state, guestId)),
            );
          },
          onSuggestAll: () {
            final hotelId = state.hotelId;
            if (hotelId == null) return;
            unawaited(
              _place(hotelId, [
                for (final guest in state.suggested)
                  (guest.guestId, guest.suggestedRoomBlockId!),
              ]),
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
                      onFailed: _failedAt(HostProgramRoomsPart.blocks, hotelId),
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
                      onFailed: _failedAt(
                        HostProgramRoomsPart.links,
                        hotel.hotelId,
                      ),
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

  /// Places each guest in the block beside them: one by [name], or everyone a
  /// block is suggested for. A guest who is being placed already is left out.
  Future<void> _place(
    String hotelId,
    List<(String, String)> asked, {
    String? name,
  }) async {
    final placements = [
      for (final placement in asked)
        if (!_placing.containsKey(placement.$1)) placement,
    ];
    if (placements.isEmpty) return;
    final everyone = name == null;
    final failed = _failedAt(HostProgramRoomsPart.waiting, hotelId);
    if (everyone) failed(null);
    final l10n = context.l10n;
    // Captured before the first write: placing continues, and the board
    // still refreshes, if the screen closes mid-way.
    final logger = ref.read(errorLoggerProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      for (final (guestId, roomBlockId) in placements) {
        _placing[guestId] = roomBlockId;
        _notPlaced.remove(guestId);
      }
      if (everyone) _placingEveryone = true;
    });
    var placed = 0;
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
      final message = appErrorMessage(
        error,
        l10n: l10n,
        context: AppErrorContext.event,
      );
      if (everyone) {
        failed(message);
      } else if (mounted) {
        final (guestId, roomBlockId) = placements.single;
        setState(
          () => _notPlaced[guestId] = (
            guestId: guestId,
            name: name,
            roomBlockId: roomBlockId,
            message: message,
          ),
        );
      }
    }
    refreshHostProgramRoomsIn(container, widget.programId, hotelId);
    if (!mounted) return;
    setState(() {
      for (final (guestId, _) in placements) {
        _placing.remove(guestId);
      }
      if (everyone) _placingEveryone = false;
      // A guest stays picked until they have a room.
      if (placements.take(placed).any((done) => done.$1 == _guestId)) {
        _guestId = null;
      }
    });
    if (placed > 0) {
      showCatchNotice(context, l10n.hostProgramRoomsPlaced(count: placed));
    }
  }

  static String _nameOf(HostProgramRoomsState state, String guestId) =>
      state.waiting
          .where((guest) => guest.guestId == guestId)
          .firstOrNull
          ?.displayName ??
      '';
}
