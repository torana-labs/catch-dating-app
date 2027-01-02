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
    this.onTap,
  });

  final OrganizerProgramListRow program;
  final OrganizerFunctionDetail function;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final start = function.startsAt;
    return CatchEventRow(
      title: function.name,
      support: [
        AppTimeFormatters.time(start),
        function.venueName,
        program.title,
      ].join(' · '),
      date: CatchIndexRowDate(
        day: AppTimeFormatters.shortWeekday(start),
        date: '${start.day}',
        format: programBrandFormat(program.brandColor),
      ),
      onTap: onTap,
    );
  }
}
