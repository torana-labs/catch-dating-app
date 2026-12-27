import 'package:catch_programmes/domain/program_calendar.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// Less time than this between two venues is worth a second look.
const programTightGap = Duration(minutes: 30);

/// Something in a program's schedule the planner should check.
sealed class ProgramScheduleIssue {
  const ProgramScheduleIssue();

  /// The function to open to put it right.
  OrganizerFunctionDetail get opens;
}

/// [second] starts before [first] ends.
class ProgramScheduleOverlap extends ProgramScheduleIssue {
  const ProgramScheduleOverlap(this.first, this.second, this.overlap);

  final OrganizerFunctionDetail first;
  final OrganizerFunctionDetail second;
  final Duration overlap;

  @override
  OrganizerFunctionDetail get opens => second;
}

/// [second] is somewhere else and starts soon after [first] ends.
class ProgramScheduleTight extends ProgramScheduleIssue {
  const ProgramScheduleTight(this.first, this.second, this.gap);

  final OrganizerFunctionDetail first;
  final OrganizerFunctionDetail second;
  final Duration gap;

  @override
  OrganizerFunctionDetail get opens => second;
}

/// [function] starts on a day the program does not cover.
class ProgramScheduleOutside extends ProgramScheduleIssue {
  const ProgramScheduleOutside(this.function);

  final OrganizerFunctionDetail function;

  @override
  OrganizerFunctionDetail get opens => function;
}

/// What to check in [program]'s schedule, in time order. A conference runs
/// sessions side by side on purpose, so only a wedding or social program is
/// told about overlaps and tight gaps. A function that runs past midnight on
/// the last day is not outside the program.
List<ProgramScheduleIssue> programScheduleIssues(
  OrganizerProgramSettings program,
  List<OrganizerFunctionDetail> functions,
) {
  DateTime day(DateTime instant) {
    final local = programCalendarDateAtInstant(instant, program.timezone);
    return DateTime.utc(local.year, local.month, local.day);
  }

  final firstDay = day(program.startsAt);
  final lastDay = day(program.endsAt);
  final live = [
    for (final function in functions)
      if (function.status != ProgramFunctionStatus.cancelled) function,
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final sideBySide = program.kind == ProgramKind.corporate;
  final issues = <ProgramScheduleIssue>[];
  for (final (index, function) in live.indexed) {
    final start = day(function.startsAt);
    if (start.isBefore(firstDay) || start.isAfter(lastDay)) {
      issues.add(ProgramScheduleOutside(function));
    }
    if (sideBySide) continue;
    for (final next in live.skip(index + 1)) {
      final gap = next.startsAt.difference(function.endsAt);
      if (gap.isNegative) {
        final end = next.endsAt.isBefore(function.endsAt)
            ? next.endsAt
            : function.endsAt;
        issues.add(
          ProgramScheduleOverlap(function, next, end.difference(next.startsAt)),
        );
        continue;
      }
      if (gap < programTightGap && _elsewhere(function, next)) {
        issues.add(ProgramScheduleTight(function, next, gap));
      }
      break;
    }
  }
  return issues;
}

bool _elsewhere(OrganizerFunctionDetail a, OrganizerFunctionDetail b) =>
    a.venueName.trim().toLowerCase() != b.venueName.trim().toLowerCase();
