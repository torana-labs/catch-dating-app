import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One program as a tile in the colour its planner picked: its dates, its name, how many functions,
/// guests and flights it holds, and how many guests replied. It draws
/// nothing of its own.
class HostEventsProgramTile extends StatelessWidget {
  const HostEventsProgramTile({super.key, required this.program, this.onTap});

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
        : l10n.hostEventsProgramDates(from: '${startsAt.day}', to: day(endsAt));
    final functions = program.functionCount;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: programBrandSurface(program.brandColor),
      onPress: onTap,
      semanticLabel: program.title,
      child: CatchStack(
        gap: CatchStackGap.g4,
        children: [
          if (dates != null)
            CatchText(dates, variant: CatchTextVariant.labelKicker),
          CatchText(program.title, variant: CatchTextVariant.displaySm),
          if (functions != null)
            CatchText(
              [
                l10n.hostEventsProgramFunctions(count: functions),
                if (program.guestCount case final guests?)
                  l10n.hostEventsProgramGuests(count: guests),
                if (program.flyingInCount case final flying? when flying > 0)
                  l10n.hostEventsProgramFlying(count: flying),
              ].join(' · '),
              variant: CatchTextVariant.bodySmall,
            ),
          if (program.repliedShare case final replied?)
            CatchMeter(
              value: (replied * 100).round(),
              label: l10n.hostEventsProgramReplied(
                percent: (replied * 100).round(),
              ),
              showLabel: true,
            ),
        ],
      ),
    );
  }
}
