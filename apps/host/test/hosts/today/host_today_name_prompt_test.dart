import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/host_profile_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/host_profile.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host_today_fixtures.dart';

// A team member added without a host profile is asked for the name the team
// sees. The name is theirs to type: the sheet never starts from the guest
// profile, which stays private (host team access spec, decision 7).

const _addName = ValueKey<String>('host-today-add-name');

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a member with no host profile is asked for a name and saves '
      'one they type', (tester) async {
    final profiles = _Profiles();
    await _pump(tester, hostProfile: Stream.value(null), profiles: profiles);

    expect(find.byKey(_addName), findsOneWidget);
    expect(find.text('Add the name your team sees'), findsOneWidget);

    await tester.tap(find.text('Add name'));
    await pumpFeatureUi(tester);
    final nameField = find.descendant(
      of: find.ancestor(
        of: find.text('Your name'),
        matching: find.byType(CatchField),
      ),
      matching: find.byType(TextField),
    );
    // The guest profile's first name is never offered.
    expect(tester.widget<TextField>(nameField).controller?.text ?? '', isEmpty);
    expect(find.text('Private Guest'), findsNothing);

    await tester.enterText(nameField, 'Asha Example');
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-profile-save')),
    );
    await pumpFeatureUi(tester);

    expect(profiles.ensured, ['Asha Example']);
    expect(profiles.saved, ['Asha Example']);
  });

  testWidgets('a member with a host profile is not asked', (tester) async {
    await _pump(
      tester,
      hostProfile: Stream.value(
        HostProfile(
          uid: 'host-1',
          displayName: 'Asha Example',
          status: HostProfileStatus.active,
          createdAt: DateTime(2026, 12),
          updatedAt: DateTime(2026, 12),
        ),
      ),
    );

    expect(find.byKey(_addName), findsNothing);
  });

  testWidgets('nothing is asked while the host profile is still loading', (
    tester,
  ) async {
    await _pump(tester, hostProfile: StreamController<HostProfile?>().stream);

    expect(find.byKey(_addName), findsNothing);
  });

  testWidgets('nothing is asked when the host profile cannot be read', (
    tester,
  ) async {
    await _pump(
      tester,
      hostProfile: Stream.error(StateError('host profile read failed')),
    );

    expect(find.byKey(_addName), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required Stream<HostProfile?> hostProfile,
  _Profiles? profiles,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        hostOperableOrganizersProvider(
          'host-1',
        ).overrideWithValue(AsyncData([buildOrganizer(id: 'org-1')])),
        hostOrganizerSelectionProvider(
          'host-1',
        ).overrideWithBuild((ref, notifier) => null),
        watchUserProfileProvider.overrideWith(
          (ref) =>
              Stream.value(buildUser(uid: 'host-1', name: 'Private Guest')),
        ),
        watchHostProfileProvider('host-1').overrideWith((ref) => hostProfile),
        hostTodayControllerProvider.overrideWith(
          (ref, request) => const HostTodayState(status: HostTodayStatus.empty),
        ),
        hostProfileRepositoryProvider.overrideWithValue(
          profiles ?? _Profiles(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => CatchNoticeOverlay(child: child!),
        home: HostTodayScreen(now: todayNow),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

class _Profiles extends Fake implements HostProfileRepository {
  final ensured = <String>[];
  final saved = <String>[];

  @override
  Future<void> ensureHostProfile({
    required String uid,
    required String displayName,
  }) async {
    ensured.add(displayName);
  }

  @override
  Future<void> saveHostProfile({
    required String uid,
    required String displayName,
    String? roleTitle,
    String? bio,
  }) async {
    saved.add(displayName);
  }
}
