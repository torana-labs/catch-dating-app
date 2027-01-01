// Marketing capture `host_duplicates_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/people/people_fixtures.dart';

/// Two people who each turned up twice, once from a booking and once from a
/// spreadsheet, with what makes each pair the same person.
final hostDuplicatesPhoneCapture = ScreenCaptureEntry(
  id: 'host_duplicates_phone',
  routeIds: const <String>['hostPeopleDuplicatesScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.duplicates'],
  disableAnimations: true,
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    for (final view in HostDuplicatesFilter.values)
      hostDuplicatesControllerProvider(
        peopleOrganizer.id,
        view,
      ).overrideWithValue(
        HostDuplicatesState(
          status: HostDuplicatesStatus.ready,
          pairs: [
            _pair(0, 'Rhea Kapoor', 'Rhea K'),
            _pair(1, 'Kabir Rao', 'K. Rao', sameEmail: true),
          ],
          openCount: 2,
        ),
      ),
  ],
  builder: (context) =>
      HostPeopleDuplicatesScreen(organizerId: peopleOrganizer.id),
);

HostContactMergeCandidate _pair(
  int index,
  String booked,
  String imported, {
  bool sameEmail = false,
}) {
  final phone = '+9198200000${10 + index}';
  final email = '${booked.split(' ').first.toLowerCase()}@example.com';
  return HostContactMergeCandidate.fromMap({
    'candidateId': 'pair-$index',
    'contacts': [
      {
        'contactId': 'pair-$index-booked',
        'displayName': booked,
        'phoneE164': phone,
        'email': email,
        'linkedAccount': true,
        'primarySource': 'catchBooking',
        'revision': 3,
      },
      {
        'contactId': 'pair-$index-imported',
        'displayName': imported,
        'phoneE164': sameEmail ? null : phone,
        'email': sameEmail ? email : null,
        'linkedAccount': false,
        'primarySource': 'hostImport',
        'revision': 1,
      },
    ],
    'matchKinds': [sameEmail ? 'sameEmail' : 'sameVerifiedPhone'],
    'confidence': 'verified',
    'sourceKinds': ['catchBooking', 'hostImport'],
    'sharedEventIds': ['e1', 'e2'],
    'sharedEventCount': 2 + index,
    'updatedAtMillis': 1790000000000,
    'decisionState': 'none',
    'decisionRevision': null,
    'canReopen': false,
  });
}
