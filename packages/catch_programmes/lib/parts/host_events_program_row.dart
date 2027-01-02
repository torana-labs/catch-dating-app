import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One program among the organizer's events: its first day on a date tile in
/// the color its planner picked, its name, its dates with how many functions,
/// guests and flights it holds, and how many guests replied. It draws nothing
/// of its own.
class HostEventsProgramRow extends StatelessWidget {
  const HostEventsProgramRow({super.key, required this.program, this.onTap});

  final OrganizerProgramListRow program;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final startsAt = program.startsAt;
    final endsAt = program.endsAt;
    String day(DateTime value) =>
        '${value.day} ${AppTimeFormatters.longMonth(value)}';
    final dates = startsAt == null
        ? null
        : endsAt == null || endsAt == startsAt
        ? day(startsAt)
        : l10n.hostEventsProgramDates(
            from: startsAt.month == endsAt.month
                ? '${startsAt.day}'
                : day(startsAt),
            to: day(endsAt),
          );
    final parts = [
      ?dates,
      if (program.functionCount case final functions?)
        l10n.hostEventsProgramFunctions(count: functions),
      if (program.guestCount case final guests?)
        l10n.hostEventsProgramGuests(count: guests),
      if (program.flyingInCount case final flying? when flying > 0)
        l10n.hostEventsProgramFlying(count: flying),
    ];
    final replied = switch (program.repliedShare) {
      final share? => (share * 100).round(),
      null => null,
    };
    return CatchIndexRow(
      title: program.title,
      meta: [
        ...parts,
        if (replied != null) l10n.hostEventsProgramReplied(percent: replied),
      ].join(' · '),
      date: startsAt == null
          ? CatchIndexRowDate.none(
              CatchIcons.date,
              format: programBrandFormat(program.brandColor),
            )
          : CatchIndexRowDate(
              day: AppTimeFormatters.shortWeekday(startsAt),
              date: '${startsAt.day}',
              format: programBrandFormat(program.brandColor),
            ),
      onTap: onTap,
      end: const CatchRowEnd.opens(),
    );
  }
}
