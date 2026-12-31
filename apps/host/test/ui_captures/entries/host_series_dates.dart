import 'package:catch_events/domain/event_series_publication.dart';
import 'package:catch_host_app/events/series/series_dates_state.dart';
import 'package:catch_host_app/events/series/widgets/series_dates_sheet.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

import '../../support/events/series_dates_fixtures.dart';

Widget _sheet(HostSeriesDatesState state) => CatchRoot(
  child: Align(
    alignment: Alignment.bottomCenter,
    child: HostSeriesDatesSheet(
      dates: seriesFixtureDates,
      state: state,
      onPublish: (_) {},
      onDone: () {},
    ),
  ),
);

/// The drafts of a weekly event, opened from Today: before they are
/// published, and with one that could not be.
final hostSeriesDatesCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_today_weekly_dates',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _sheet(const HostSeriesDatesState()),
  ),
  ScreenCaptureEntry(
    id: 'host_today_weekly_dates_result',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _sheet(
      const HostSeriesDatesState(
        outcomes: {
          'week-1': EventSeriesDateOutcome.published,
          'week-2': EventSeriesDateOutcome.overlaps,
          'week-3': EventSeriesDateOutcome.published,
        },
      ),
    ),
  ),
];
