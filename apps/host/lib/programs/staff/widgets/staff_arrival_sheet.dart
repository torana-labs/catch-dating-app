import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Every move a party allows, in a sheet over the curb: the party and its
/// summary, one button per move and Close.
class StaffArrivalSheet extends StatelessWidget {
  const StaffArrivalSheet({
    super.key,
    required this.row,
    required this.blocked,
    required this.onMove,
    required this.onClose,
    this.now,
  });

  /// Replaces the phone's clock, which says who is due.
  final DateTime? now;

  final ArrivalsRosterRow row;

  /// The party takes no new move until its saved change is sorted.
  final bool blocked;
  final ValueChanged<StaffArrivalMove> onMove;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final flight = staffArrivalFlight(l10n, row);
    final moves = staffArrivalMoves(row, now: now);
    return CatchSheet.sections(
      key: const ValueKey<String>('staff-arrival-sheet'),
      [
        CatchStack(
          children: [
            for (final move in moves)
              CatchButton(
                key: ValueKey<String>('staff-arrival-move-${move.name}'),
                label: staffArrivalMoveLabel(l10n, move),
                variant: move == StaffArrivalMove.disrupted
                    ? CatchButtonVariant.danger
                    : move == moves.first &&
                          move != StaffArrivalMove.release &&
                          (move != StaffArrivalMove.ready ||
                              staffArrivalDue(row, now: now))
                    ? CatchButtonVariant.primary
                    : CatchButtonVariant.secondary,
                fullWidth: true,
                onPressed: blocked ? null : () => onMove(move),
              ),
          ],
        ),
      ],
      title: row.partyTitle,
      subtitle: [
        if (row.readiness != TravelLegReadiness.ready) ...[
          if (row.curbAt case final at?) AppTimeFormatters.time(at.toLocal()),
          staffArrivalFlightStatus(l10n, row),
        ],
        ?flight,
        staffArrivalSummary(l10n, row),
      ].join(' · '),
      secondary: CatchDockAction(
        label: l10n.hostStaffClose,
        onPressed: onClose,
      ),
    );
  }
}
