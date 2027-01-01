import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// A clock time short enough for a row's time column: "7:30".
String staffClock(DateTime at) => AppTimeFormatters.clock(at.toLocal());

/// When and where a function runs: "7:30 to 11:00 PM · Durbar hall".
String staffFunctionWhen(ProgramFunction function) => [
  AppTimeFormatters.timeSpan(
    function.startsAt.toLocal(),
    function.endsAt.toLocal(),
  ),
  ?function.venueName,
].join(' · ');
