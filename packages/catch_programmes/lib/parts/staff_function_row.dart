import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A clock time short enough for a row's time column: "7:30".
String staffClock(DateTime at) => AppTimeFormatters.clock(at.toLocal());

/// When and where a function runs: "7:30 to 11:00 PM · Durbar hall".
String staffFunctionWhen(AppLocalizations l10n, ProgramFunction function) => [
  l10n.hostStaffTimeRange(
    start: AppTimeFormatters.time(function.startsAt.toLocal()),
    end: AppTimeFormatters.time(function.endsAt.toLocal()),
  ),
  ?function.venueName,
].join(' · ');
