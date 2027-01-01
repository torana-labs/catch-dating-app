import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One function on the attendance page: how many came, out of how many said
/// yes, and who did not come or was not on the list. Zeros are left out.
class ProgramFunctionAttendanceRow extends StatelessWidget {
  const ProgramFunctionAttendanceRow({
    super.key,
    required this.name,
    required this.attendance,
  });

  final String name;
  final ProgramFunctionAttendance attendance;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final came = attendance.checkedInGuests;
    final coming = attendance.attendingGuests;
    return CatchIndexRow(
      title: name,
      titleMaxLines: 2,
      subtitle: [
        if (coming > 0) l10n.hostProgramAttendanceSaidYes(count: coming),
        if (attendance.noShowGuests > 0)
          l10n.hostProgramAttendanceMissed(count: attendance.noShowGuests),
        if (attendance.walkInGuests > 0)
          l10n.hostProgramAttendanceWalkIns(count: attendance.walkInGuests),
      ].join(' · '),
      // More can come than said yes: someone who never replied, or a walk-in.
      progress: came == 0 || coming < came
          ? null
          : CatchIndexRowProgress(value: came, max: coming, label: name),
      end: came == 0
          ? const CatchRowEnd.none()
          : CatchRowEnd.value(l10n.hostProgramAttendanceCameCount(count: came)),
      onTap: null,
    );
  }
}
