import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// When and where a function runs: "7:30 to 11:00 PM · Durbar hall".
String staffFunctionWhen(ProgramFunction function) => [
  AppTimeFormatters.timeSpan(
    function.startsAt.toLocal(),
    function.endsAt.toLocal(),
  ),
  ?function.venueName,
].join(' · ');
