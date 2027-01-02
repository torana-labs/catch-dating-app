import 'package:catch_host_app/live/formats/formats_crawl_controller.dart';
import 'package:catch_host_app/live/formats/widgets/formats_crawl_change_sheet.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

import '../../support/live/formats_fixtures.dart';
import '../shared/host_live_capture.dart';

/// Changing the crawl's next stop on the night, with the message everyone
/// booked will get.
final hostFormatsCrawlChangePhoneCapture = ScreenCaptureEntry(
  id: 'host_formats_crawl_change_phone',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  builder: (context) {
    final state = hostFormatsCrawlState(
      event: crawlEvent,
      host: 'Night Shift Socials',
      attendees: crawlAttendees(),
      plan: EventSuccessPlan.defaultForEvent(crawlEvent, now: crawlNow),
    );
    return AppRoleCapture(
      role: AppRole.host,
      child: CatchRoot(
        theme: CatchThemeMode.night,
        child: CatchScreen(
          body: const SizedBox.shrink(),
          overlay: HostFormatsCrawlChangeSheet(
            stop: state.stops[1],
            number: 2,
            onChange: (_, _, _) {},
          ),
        ),
      ),
    );
  },
);
