import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

/// People as a host sees it with only what the owner turned on.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Set<OrganizerPermission> can, {
    HostAudienceView view = HostAudienceView.people,
  }) async {
    tester.view.physicalSize = const Size(390, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          organizerMemberProvider(
            OrganizerTabRequest(
              organizer: peopleOrganizer,
              uid: peopleOrganizerScope.uid!,
            ),
          ).overrideWithValue(
            OrganizerMember(isOwner: false, can: can, ownerName: 'Mira'),
          ),
          hostCanProvider(
            peopleOrganizer.id,
            OrganizerPermission.contacts,
          ).overrideWithValue(can.contains(OrganizerPermission.contacts)),
        ],
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostPeopleScreen(view: view),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Finder key(String value) => find.byKey(ValueKey<String>(value));

  testWidgets('without contact details, people can be seen but not '
      'downloaded or added', (tester) async {
    await pump(tester, {OrganizerPermission.guests});
    expect(find.text('Rhea Kapoor'), findsWidgets);
    expect(key('host-people-export'), findsNothing);
    expect(key('host-people-add'), findsNothing);
  });

  testWidgets('with contact details, both are back', (tester) async {
    await pump(tester, {
      OrganizerPermission.guests,
      OrganizerPermission.contacts,
    });
    expect(key('host-people-export'), findsOneWidget);
    expect(key('host-people-add'), findsOneWidget);
  });

  testWidgets('without messages, the Messages view says who to ask', (
    tester,
  ) async {
    await pump(tester, {
      OrganizerPermission.guests,
    }, view: HostAudienceView.messages);
    expect(key('host-messages-locked'), findsOneWidget);
    expect(key('host-messages-compose'), findsNothing);
    expect(find.textContaining('Mira'), findsOneWidget);
  });
}
