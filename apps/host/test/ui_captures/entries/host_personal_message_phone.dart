// Marketing capture `host_personal_message_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_menu.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

const _message =
    'Hi Rhea, we saved you a seat for trivia on Tuesday. Same team as last '
    'time?';

/// A message to one guest, written on their record before it opens in the
/// host's own WhatsApp.
final hostPersonalMessagePhoneCapture = ScreenCaptureEntry(
  id: 'host_personal_message_phone',
  routeIds: const <String>['hostCustomerDetailScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.personalMessage'],
  disableAnimations: true,
  includeOverlays: true,
  providerOverrides: [
    ...hostPeopleCaptureOverrides(
      person: personState(detail: peopleDetail(phoneE164: '+919820000010')),
    ),
    hostAudienceControllerProvider.overrideWithValue(_NoSends()),
    eventRepositoryProvider.overrideWithValue(FakeEventRepository()),
  ],
  drive: (tester) async {
    await tester.tap(find.byType(HostPersonMenu));
    await pumpFeatureUi(tester);
    await tester.tap(_menuItem('Write on WhatsApp'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(HostPeopleTextSheet),
        matching: find.byType(EditableText),
      ),
      _message,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpFeatureUi(tester);
  },
  builder: (context) => hostPersonCapture(),
);

/// The person's history names the same send, so this looks in the open menu.
Finder _menuItem(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is CatchMenuRow),
  matching: find.text(label),
);

/// The message is only written here; nothing is prepared or sent.
class _NoSends extends Fake implements HostAudienceController {}
