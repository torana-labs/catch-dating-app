// Marketing capture `host_advocates_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

const _advocate = {HostAudienceSegment.advocate};
const _counts = {
  HostAudienceSegment.reliableAttendee: 212,
  HostAudienceSegment.advocate: 6,
  HostAudienceSegment.activeMember: 46,
  HostAudienceSegment.whatsappReachable: 640,
};

/// The Advocates group in People: the guests whose own link brought a friend.
final hostAdvocatesPhoneCapture = ScreenCaptureEntry(
  id: 'host_advocates_phone',
  routeIds: const <String>['hostAudienceScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.advocates'],
  disableAnimations: true,
  providerOverrides: [
    ...hostPeopleCaptureOverrides(state: _everyone),
    hostPeopleControllerProvider(
      HostPeopleRequest(organizerId: peopleOrganizer.id, more: _advocate),
    ).overrideWithValue(_advocates),
    // On a wide window the first of them stands open beside the list.
    hostPersonControllerProvider(
      peopleOrganizer.id,
      'advocate-0',
    ).overrideWithValue(personState()),
  ],
  // The group is one of the filters, chosen in the filter sheet.
  drive: (tester) async {
    await tester.tap(find.byType(CatchSearchFilterButton));
    await pumpFeatureUi(tester);
    final advocates = find.byKey(const ValueKey('host-people-more-advocate'));
    await tester.ensureVisible(advocates);
    await pumpFeatureUi(tester);
    await tester.tap(advocates);
    await pumpFeatureUi(tester);
    Navigator.of(tester.element(advocates)).pop();
    await pumpFeatureUi(tester);
  },
  builder: (context) => hostPeopleCapture(),
);

final _everyone = HostPeopleState(
  status: HostPeopleStatus.ready,
  filters: peopleState().filters,
  moreCounts: _counts,
  people: peopleContacts,
  matchCount: 1284,
  canLoadMore: true,
);

final _advocates = HostPeopleState(
  status: HostPeopleStatus.ready,
  filters: peopleState().filters,
  more: _advocate,
  moreCounts: _counts,
  matchCount: 6,
  people: [
    for (final (index, (name, nights, day)) in const [
      ('Rhea Kapoor', 6, 20),
      ('Aanya Sharma', 11, 27),
      ('Sameer Shah', 4, 25),
      ('Meera Iyer', 8, 20),
      ('Neel Verma', 3, 13),
      ('Ishita Rao', 5, 27),
    ].indexed)
      peopleContact(
        'advocate-$index',
        name,
        nights: nights,
        last: DateTime(2026, 10, day),
        segments: _advocate,
      ),
  ],
);
