import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_web_link.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// IDs for the hotels (RbProgIdTracker), from `listProgramIdTracker`.
/// Accept and Ask for a clearer photo run `decideProgramGuestId`; Send to
/// the hotels shares the hotel's front-desk link (`issueProgramWebLink`,
/// hotelHandover); Remind opens a planned message.
class HostProgramIdTrackerScreen extends ConsumerStatefulWidget {
  const HostProgramIdTrackerScreen({
    super.key,
    required this.programId,
    this.initialGuestId,
  });

  final String programId;

  /// The guest whose ID opens beside the list.
  final String? initialGuestId;

  @override
  ConsumerState<HostProgramIdTrackerScreen> createState() =>
      _HostProgramIdTrackerScreenState();
}

class _HostProgramIdTrackerScreenState
    extends ConsumerState<HostProgramIdTrackerScreen> {
  String? _hotelId;
  HostProgramIdFilter _filter = HostProgramIdFilter.all;
  late String? _guestId = widget.initialGuestId;
  ProgramGuestIdDecision? _deciding;
  bool _decisionFailed = false;

  Future<void> _decide(
    ProgramIdTrackerRow row,
    ProgramGuestIdDecision decision,
  ) async {
    if (_deciding != null) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _deciding = decision;
      _decisionFailed = false;
    });
    var ok = true;
    try {
      await ref
          .read(hostProgramPlannerCommandsProvider.notifier)
          .decideGuestId(
            programId: widget.programId,
            row: row,
            decision: decision,
            requestId:
                'guest-id-${DateTime.now().microsecondsSinceEpoch}-'
                '${_random.nextInt(1 << 30)}',
          );
    } on Object {
      ok = false;
    }
    container.invalidate(programIdTrackerProvider(widget.programId, _hotelId));
    if (!mounted) return;
    setState(() {
      _deciding = null;
      _decisionFailed = !ok;
    });
  }

  Future<void> _sendToHotel(String hotelId, String hotelName) =>
      shareHostProgramWebLink(
        context,
        programId: widget.programId,
        kind: ProgramWebLinkKind.hotelHandover,
        subjectId: hotelId,
        subject: context.l10n.hostProgramIdsLinkSubject(hotel: hotelName),
        failed: context.l10n.hostProgramIdsSendFailed,
      );

  @override
  Widget build(BuildContext context) {
    final programId = widget.programId;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programIdTrackerProvider(programId, _hotelId)),
    );
    final tracker = read.value;
    final hotels = tracker?.hotels ?? const [];
    final sendTo = hotels.length == 1
        ? hotels.single
        : hotels.where((hotel) => hotel.hotelId == _hotelId).firstOrNull;
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen.fixed(
        key: const ValueKey<String>('host-programme-id-tracker-screen'),
        body: HostProgramIdTrackerBody(
          status: hostProgramStatusOf(read),
          tracker: tracker,
          filter: _filter,
          selectedGuestId: _guestId,
          deciding: _deciding,
          decisionFailed: _decisionFailed,
          onBack: () => hostWorkspaceBack(context),
          onHotel: (hotelId) => setState(() {
            _hotelId = hotelId;
            _guestId = null;
          }),
          onFilter: (filter) => setState(() => _filter = filter),
          onSelect: (row) => setState(() {
            _guestId = _guestId == row.guestId ? null : row.guestId;
            _decisionFailed = false;
          }),
          onDecide: (row, decision) => unawaited(_decide(row, decision)),
          onSendToHotels: sendTo == null
              ? null
              : () => unawaited(_sendToHotel(sendTo.hotelId, sendTo.name)),
          onRemind: () =>
              openHostProgramPage(context, programId, HostProgramPage.message),
          onRetry: () =>
              ref.invalidate(programIdTrackerProvider(programId, _hotelId)),
        ),
      ),
    );
  }
}
