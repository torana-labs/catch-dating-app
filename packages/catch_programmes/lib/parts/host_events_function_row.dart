import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One program function among the organizer's events, on its own date: the
/// date tile in a light tint of the program's colour, the function's name,
/// the program it belongs to, and its time and venue. It draws nothing of
/// its own.
class HostEventsFunctionRow extends StatelessWidget {
  const HostEventsFunctionRow({
    super.key,
    required this.program,
    required this.function,
    this.tonight = false,
    this.onTap,
  });

  final OrganizerProgramListRow program;
  final OrganizerFunctionDetail function;

  /// It runs today.
  final bool tonight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final start = function.startsAt;
    return CatchIndexRow(
      title: function.name,
      subtitle: program.title,
      meta: '${AppTimeFormatters.time(start)} · ${function.venueName}',
      date: CatchIndexRowDate(
        day: AppTimeFormatters.shortWeekday(start),
        date: '${start.day}',
        format: programBrandFormat(program.brandColor),
      ),
      density: CatchIndexRowSize.regular,
      onTap: onTap,
      end: tonight
          ? CatchRowEnd.value(context.l10n.hostEventsRowTonight)
          : const CatchRowEnd.opens(),
    );
  }
}
