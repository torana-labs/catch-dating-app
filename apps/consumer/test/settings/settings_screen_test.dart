import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_consumer_app/settings/blocked_people_screen.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_consumer_app/settings/settings_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/form_profile_repository.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final entry in <String, Stream<UserProfile?>>{
    'missing': Stream.value(null),
    'loading': const Stream.empty(),
    'error': Stream.error(StateError('unavailable')),
  }.entries) {
    testWidgets(
      'profile-unavailable settings keep account actions without preference writes ${entry.key}',
      (tester) async {
        final container = _settingsContainer(
          user: buildUser(),
          profileStream: entry.value,
          blockedUsers: const [],
        );
        addTearDown(container.dispose);
        await _pumpSettings(tester, container);
        // Locked while the account loads; left out when there is none to read.
        for (final key in [
          SettingsKeys.eventRemindersSwitch,
          SettingsKeys.showInCrossPathsSwitch,
        ]) {
          if (entry.key == 'loading') {
            expect(
              tester.widget<CatchSettingRow>(find.byKey(key)).onChanged,
              isNull,
            );
          } else {
            expect(find.byKey(key), findsNothing);
          }
        }
        expect(
          tester
              .widget<CatchButton>(find.byKey(SettingsKeys.signOutButton))
              .onPressed,
          isNotNull,
        );
        expect(
          tester
              .widget<CatchLinkRow>(find.byKey(SettingsKeys.deleteAccountRow))
              .onTap,
          isNotNull,
        );
      },
    );
  }

  testWidgets('renders profile-backed settings and empty blocked state', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(phoneNumber: '+919876543210'),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(SettingsKeys.blockedRow),
        matching: find.text('None'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(SettingsKeys.eventRemindersSwitch), findsOneWidget);
    // Nothing reads these two yet, so a switch would change nothing.
    expect(find.text('Email updates'), findsNothing);
    expect(find.text('Show me on map'), findsNothing);
    expect(find.byKey(SettingsKeys.showInCrossPathsSwitch), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);
    expect(find.text('Privacy policy'), findsNothing);
    expect(find.text('Terms'), findsNothing);
    expect(find.text('${Brand.name} 1.0.1 · made in Bombay'), findsOneWidget);
    expect(find.byType(CatchTopBar), findsOneWidget);
  });

  testWidgets(
    'shows the private Cross Paths toggle as a shipped privacy control',
    (tester) async {
      final userRepository = _FakeSettingsUserProfileRepository();
      final container = _settingsContainer(
        user: buildUser().copyWith(prefsShowInCrossPaths: false),
        blockedUsers: const [],
        userRepository: userRepository,
      );
      addTearDown(container.dispose);

      await _pumpSettings(tester, container);
      await tester.scrollUntilVisible(
        find.byKey(SettingsKeys.showInCrossPathsSwitch),
        300,
      );
      await tester.tap(find.byKey(SettingsKeys.showInCrossPathsSwitch));
      await pumpFeatureUi(tester);

      expect(userRepository.updatedFields, {'prefsShowInCrossPaths': true});
    },
  );

  testWidgets('settings rows align to the section text lane', (tester) async {
    final container = _settingsContainer(
      user: buildUser(phoneNumber: '+919876543210'),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    // The rows sit on the section's own text lane, with no inset of
    // their own.
    await tester.ensureVisible(find.text('Phone number'));
    await tester.pump();
    final sectionLeft = tester.getTopLeft(find.text('Account')).dx;
    final rowTextLeft = tester.getTopLeft(find.text('Phone number')).dx;

    expect(rowTextLeft, moreOrLessEquals(sectionLeft, epsilon: 0.5));
  });

  testWidgets('renders profile provider loading state without blank rows', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(),
      profileStream: const Stream.empty(),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    // Empty, and in its place, until the number is known.
    expect(find.byKey(SettingsKeys.phoneRow), findsOneWidget);
    // No switch says off before the answer is known.
    expect(find.byKey(SettingsKeys.eventRemindersSwitch), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(SettingsKeys.blockedRow),
        matching: find.text('None'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('an account that did not load is said once, over the rest', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(),
      profileStream: Stream.error(StateError('profile failed')),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    final failed = find.textContaining('Your account didn’t load');
    expect(failed, findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(SettingsKeys.phoneRow), findsNothing);
    expect(
      tester.getTopLeft(failed).dy,
      lessThan(tester.getTopLeft(find.byKey(SettingsKeys.whatsAppRow)).dy),
    );
  });

  testWidgets('a guest with no profile yet sees how to set it up first', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(),
      profileStream: Stream.value(null),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    expect(
      tester.getTopLeft(find.byKey(SettingsKeys.setupRow)).dy,
      lessThan(tester.getTopLeft(find.byKey(SettingsKeys.whatsAppRow)).dy),
    );
  });

  for (final (:form, :opens) in [
    (form: true, opens: Routes.formProfilesScreen),
    (form: false, opens: Routes.onboardingScreen),
  ]) {
    testWidgets('setting up a profile opens ${opens.name}, form: $form', (
      tester,
    ) async {
      final container = _settingsContainer(
        user: buildUser(),
        profileStream: Stream.value(null),
        blockedUsers: const [],
        forms: _Forms(form: form),
      );
      addTearDown(container.dispose);
      String? opened;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const _SettingsTestPrimer(child: SettingsScreen()),
          ),
          for (final route in [
            Routes.formProfilesScreen,
            Routes.onboardingScreen,
          ])
            GoRoute(
              path: route.path,
              builder: (_, state) {
                opened = state.uri.path;
                return const SizedBox();
              },
            ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(SettingsKeys.setupRow));
      await pumpFeatureUi(tester);
      expect(opened, opens.path);
    });
  }

  testWidgets('preference switches write through SettingsController', (
    tester,
  ) async {
    final userRepository = _FakeSettingsUserProfileRepository();
    final container = _settingsContainer(
      user: buildUser().copyWith(prefsEventReminders: false),
      userRepository: userRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    await tester.tap(find.byKey(SettingsKeys.eventRemindersSwitch));
    await pumpFeatureUi(tester);

    expect(userRepository.updatedUid, 'runner-1');
    expect(userRepository.updatedFields, {'prefsEventReminders': true});
  });

  testWidgets('two switches changed quickly are both saved, and one that fails '
      'goes back alone', (tester) async {
    final gate = Completer<void>();
    final userRepository = _FakeSettingsUserProfileRepository(
      throwOnUpdate: true,
    )..gate = gate;
    final container = _settingsContainer(
      user: buildUser().copyWith(
        prefsEventReminders: false,
        prefsWeeklyDigest: false,
      ),
      userRepository: userRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    final reminders = find.byKey(SettingsKeys.eventRemindersSwitch);
    final weekly = find.byKey(SettingsKeys.weeklyRoundupSwitch);
    for (final row in [reminders, weekly]) {
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
    }
    userRepository.gate = null;
    gate.complete();
    await pumpFeatureUi(tester);

    expect(tester.widget<CatchSettingRow>(reminders).value, isFalse);
    expect(tester.widget<CatchSettingRow>(weekly).value, isTrue);
    expect(userRepository.updatedFields, {'prefsWeeklyDigest': true});
    expect(
      find.widgetWithText(
        CatchNotice,
        'That wasn’t saved. Something went wrong. Try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a switch tapped twice goes back to what is saved when both '
      'fail', (tester) async {
    final gate = Completer<void>();
    final userRepository = _FakeSettingsUserProfileRepository(
      throwOnUpdate: true,
    )..gate = gate;
    final container = _settingsContainer(
      user: buildUser().copyWith(prefsEventReminders: false),
      userRepository: userRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    final reminders = find.byKey(SettingsKeys.eventRemindersSwitch);
    await tester.tap(reminders);
    await tester.pump();
    await tester.tap(reminders);
    await tester.pump();
    userRepository
      ..gate = null
      ..throwOnUpdate = true;
    gate.complete();
    await pumpFeatureUi(tester);

    expect(tester.widget<CatchSettingRow>(reminders).value, isFalse);
    expect(find.textContaining('That wasn’t saved.'), findsOneWidget);
  });

  testWidgets('a guest can turn on the weekly round-up', (tester) async {
    final userRepository = _FakeSettingsUserProfileRepository();
    final container = _settingsContainer(
      user: buildUser(),
      userRepository: userRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    final weekly = find.byKey(SettingsKeys.weeklyRoundupSwitch);
    await tester.ensureVisible(weekly);
    await tester.pump();
    await tester.tap(weekly);
    await pumpFeatureUi(tester);

    expect(userRepository.updatedFields, {'prefsWeeklyDigest': true});
  });

  testWidgets('profile answer switches live with the profile, not here', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(),
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    expect(find.text('Profile answers guests see'), findsNothing);
  });

  testWidgets('failed preference writes roll back optimistic switch state', (
    tester,
  ) async {
    final userRepository = _FakeSettingsUserProfileRepository(
      throwOnUpdate: true,
    );
    final container = _settingsContainer(
      user: buildUser().copyWith(prefsEventReminders: false),
      userRepository: userRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    await tester.tap(find.byKey(SettingsKeys.eventRemindersSwitch));
    await pumpFeatureUi(tester);

    final eventRemindersField = tester.widget<CatchSettingRow>(
      find.byKey(SettingsKeys.eventRemindersSwitch),
    );
    expect(eventRemindersField.value, isFalse);
    // Over the switch it is about, and still there later.
    final notice = find.widgetWithText(
      CatchNotice,
      'That wasn’t saved. Something went wrong. Try again.',
    );
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
    expect(notice, findsOneWidget);
    final row = find.byKey(SettingsKeys.eventRemindersSwitch);
    expect(
      tester.getBottomLeft(notice).dy,
      lessThanOrEqualTo(tester.getTopLeft(row).dy),
    );
    expect(
      tester.getTopLeft(row).dy - tester.getBottomLeft(notice).dy,
      lessThan(40),
    );

    // Another try takes it away.
    userRepository.throwOnUpdate = false;
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(notice, findsNothing);
  });

  testWidgets(
    'nothing else starts while a setting saves, and nothing else changes',
    (tester) async {
      final pendingWrite = Completer<void>();
      final authRepository = _FakeSettingsAuthRepository();
      final container = _settingsContainer(
        user: buildUser(),
        userRepository: _FakeSettingsUserProfileRepository()
          ..gate = pendingWrite,
        authRepository: authRepository,
        blockedUsers: [
          BlockedUser(
            uid: 'blocked-1',
            source: 'chat',
            createdAt: DateTime(2026, 5),
          ),
        ],
      );
      addTearDown(container.dispose);

      await _pumpSettings(tester, container);
      await tester.tap(find.byKey(SettingsKeys.eventRemindersSwitch));
      await tester.pump();

      // Everything keeps its look; a tap that would leave the page is ignored.
      for (final row in [
        SettingsKeys.launchAccessRow,
        SettingsKeys.deleteAccountRow,
        SettingsKeys.blockedRow,
      ]) {
        final link = find.byKey(row);
        expect(tester.widget<CatchLinkRow>(link).onTap, isNotNull);
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(SettingsScreen).hitTestable(), findsOneWidget);
      }
      final signOut = find.byKey(SettingsKeys.signOutButton);
      await tester.ensureVisible(signOut);
      await tester.tap(signOut);
      await tester.pump();
      expect(authRepository.signOutCallCount, 0);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is PopScope && !widget.canPop,
        ),
        findsOneWidget,
      );

      pendingWrite.complete();
      await pumpFeatureUi(tester);
    },
  );

  testWidgets('blocked account rows use profile data and unblock controller', (
    tester,
  ) async {
    final safetyRepository = _FakeSettingsSafetyRepository();
    final container = _settingsContainer(
      user: buildUser(),
      safetyRepository: safetyRepository,
      blockedUsers: [
        BlockedUser(
          uid: 'blocked-1',
          source: 'chat',
          createdAt: DateTime(2026, 5),
        ),
      ],
      publicProfiles: {
        'blocked-1': buildPublicProfile(uid: 'blocked-1', name: 'Riya'),
      },
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container, screen: const BlockedPeopleScreen());

    expect(find.text('Riya'), findsOneWidget);
    expect(find.text('Blocked from a chat'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(SettingsKeys.unblockButton('blocked-1')),
      240,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(SettingsKeys.unblockButton('blocked-1')),
        matching: find.text('Unblock'),
      ),
    );
    await pumpFeatureUi(tester);

    expect(safetyRepository.unblockedUserId, 'blocked-1');
    expect(find.text('Unblocked.'), findsOneWidget);
  });

  testWidgets('two people unblocked one after the other are both unblocked', (
    tester,
  ) async {
    final safety = _FakeSettingsSafetyRepository()
      ..unblockGate = Completer<void>();
    final container = _settingsContainer(
      user: buildUser(),
      safetyRepository: safety,
      blockedUsers: [
        for (final uid in ['blocked-1', 'blocked-2'])
          BlockedUser(uid: uid, source: 'chat', createdAt: DateTime(2026, 5)),
      ],
      publicProfiles: {
        'blocked-1': buildPublicProfile(uid: 'blocked-1', name: 'Riya'),
        'blocked-2': buildPublicProfile(uid: 'blocked-2', name: 'Tara'),
      },
    );
    addTearDown(container.dispose);
    await _pumpSettings(tester, container, screen: const BlockedPeopleScreen());

    for (final uid in ['blocked-1', 'blocked-2']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(SettingsKeys.unblockButton(uid)),
          matching: find.text('Unblock'),
        ),
      );
      await tester.pump();
    }
    safety.unblockGate!.complete();
    await pumpFeatureUi(tester);
    expect(safety.unblocked, ['blocked-1', 'blocked-2']);
  });

  testWidgets('a failed unblock says so on the page and stays there', (
    tester,
  ) async {
    final container = _settingsContainer(
      user: buildUser(),
      safetyRepository: _FakeSettingsSafetyRepository()
        ..unblockError = StateError('unblock failed'),
      blockedUsers: [
        BlockedUser(
          uid: 'blocked-1',
          source: 'chat',
          createdAt: DateTime(2026, 5),
        ),
      ],
      publicProfiles: {
        'blocked-1': buildPublicProfile(uid: 'blocked-1', name: 'Riya'),
      },
    );
    addTearDown(container.dispose);
    await _pumpSettings(tester, container, screen: const BlockedPeopleScreen());

    await tester.tap(find.text('Unblock'));
    await pumpFeatureUi(tester);

    final said = find.widgetWithText(
      CatchNotice,
      'Something went wrong. Try again.',
    );
    expect(said, findsOneWidget);
    expect(
      tester.getBottomLeft(said).dy,
      lessThan(tester.getTopLeft(find.text('Riya')).dy),
    );
    expect(find.text('Unblocked.'), findsNothing);
  });

  testWidgets('the blocked people page says when it is empty and when it '
      'failed', (tester) async {
    for (final (stream, text) in [
      (Stream.value(const <BlockedUser>[]), 'You haven’t blocked anyone'),
      (
        Stream<List<BlockedUser>>.error(StateError('blocked failed')),
        'The people you blocked didn’t load',
      ),
    ]) {
      final container = _settingsContainer(
        user: buildUser(),
        blockedUsers: const [],
        blockedUsersStream: stream,
      );
      await _pumpSettings(
        tester,
        container,
        screen: const BlockedPeopleScreen(),
      );
      expect(find.text(text), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    }
  });

  testWidgets('account section keeps the phone and sign out, not records', (
    tester,
  ) async {
    final authRepository = _FakeSettingsAuthRepository();
    final container = _settingsContainer(
      user: buildUser(),
      blockedUsers: const [],
      authRepository: authRepository,
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);

    expect(find.byKey(SettingsKeys.phoneRow), findsOneWidget);
    expect(find.byKey(SettingsKeys.launchAccessRow), findsOneWidget);
    // Payments, reviews, memberships and the Host app live on the You tab,
    // and the email is edited with the profile.
    for (final title in [
      'Payments and refunds',
      '${Brand.name} Host',
      'Your reviews',
      'My memberships',
      'Email',
      'Who can see you',
    ]) {
      expect(find.text(title), findsNothing, reason: title);
    }
    expect(find.byKey(SettingsKeys.signOutButton), findsOneWidget);

    await tester.ensureVisible(find.byKey(SettingsKeys.signOutButton));
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.signOutButton));
    await pumpFeatureUi(tester);

    expect(authRepository.signOutCallCount, 1);
  });

  testWidgets(
    'a deletion that can’t be checked says so and offers to try again',
    (tester) async {
      final safetyRepository = _FakeSettingsSafetyRepository()
        ..previewError = StateError('offline');
      final container = _settingsContainer(
        user: buildUser(),
        safetyRepository: safetyRepository,
        blockedUsers: const [],
      );
      addTearDown(container.dispose);
      await _pumpSettings(tester, container);
      await tester.scrollUntilVisible(
        find.byKey(SettingsKeys.deleteAccountRow),
        300,
      );
      await tester.pump();
      await tester.tap(find.byKey(SettingsKeys.deleteAccountRow));
      await pumpFeatureUi(tester);

      expect(find.text('Delete account?'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CatchNotice),
          matching: find.textContaining('Your account wasn’t deleted.'),
        ),
        findsOneWidget,
      );
      expect(safetyRepository.requestDeletionCallCount, 0);

      safetyRepository.previewError = null;
      final tryAgain = find.text('Try again');
      await tester.ensureVisible(tryAgain);
      await tester.tap(tryAgain);
      await pumpFeatureUi(tester);
      expect(find.text('Delete account?'), findsOneWidget);
      expect(find.byType(CatchNotice), findsNothing);
    },
  );

  testWidgets('delete account confirmation delegates to controller', (
    tester,
  ) async {
    final safetyRepository = _FakeSettingsSafetyRepository();
    final container = _settingsContainer(
      user: buildUser(),
      safetyRepository: safetyRepository,
      blockedUsers: const [],
    );
    addTearDown(container.dispose);

    await _pumpSettings(tester, container);
    await tester.scrollUntilVisible(
      find.byKey(SettingsKeys.deleteAccountRow),
      300,
    );
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.deleteAccountRow));
    await pumpFeatureUi(tester);

    expect(find.text('Delete account?'), findsOneWidget);
    expect(
      find.textContaining('You’re the only one on Harbor Club’s team'),
      findsOneWidget,
    );

    await tester.tap(find.text('Delete'));
    await tester.pump();

    expect(safetyRepository.requestDeletionCallCount, 1);
  });
}

ProviderContainer _settingsContainer({
  required UserProfile user,
  required List<BlockedUser> blockedUsers,
  Stream<List<BlockedUser>>? blockedUsersStream,
  Stream<UserProfile?>? profileStream,
  UserProfileRepository? userRepository,
  SafetyRepository? safetyRepository,
  AuthRepository? authRepository,
  ExternalUrlLauncher? externalUrlLauncher,
  Map<String, PublicProfile> publicProfiles = const {},
  FormProfileRepository? forms,
}) {
  final container = ProviderContainer(
    overrides: [
      if (forms != null) formProfileRepositoryProvider.overrideWithValue(forms),
      uidProvider.overrideWith((ref) => Stream.value(user.uid)),
      watchMyHostMembershipsProvider(
        user.uid,
      ).overrideWith((ref) => Stream.value(const [])),
      appPackageInfoProvider.overrideWith(
        (ref) async => (version: '1.0.1', buildNumber: '3'),
      ),
      authRepositoryProvider.overrideWithValue(
        authRepository ?? _FakeSettingsAuthRepository(),
      ),
      if (externalUrlLauncher != null)
        externalUrlLauncherProvider.overrideWithValue(externalUrlLauncher),
      liveBrandProvider.overrideWith((ref) async => LiveBrand.generated),
      watchUserProfileProvider.overrideWith(
        (ref) => profileStream ?? Stream.value(user),
      ),
      userProfileRepositoryProvider.overrideWith(
        (ref) => userRepository ?? _FakeSettingsUserProfileRepository(),
      ),
      safetyRepositoryProvider.overrideWith(
        (ref) => safetyRepository ?? _FakeSettingsSafetyRepository(),
      ),
      watchBlockedUsersProvider.overrideWith(
        (ref) => blockedUsersStream ?? Stream.value(blockedUsers),
      ),
      publicProfilesByIdsProvider(
        PublicProfilesQuery(blockedUsers.map((blocked) => blocked.uid)),
      ).overrideWith((ref) async => publicProfiles),
    ],
  );
  return container;
}

Future<void> _pumpSettings(
  WidgetTester tester,
  ProviderContainer container, {
  Widget screen = const SettingsScreen(),
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 1400);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: _SettingsTestPrimer(child: screen),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

class _SettingsTestPrimer extends ConsumerWidget {
  const _SettingsTestPrimer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(uidProvider);
    return child;
  }
}

class _FakeSettingsUserProfileRepository extends Fake
    implements UserProfileRepository {
  _FakeSettingsUserProfileRepository({this.throwOnUpdate = false});

  bool throwOnUpdate;

  /// Holds the next update, which then fails if asked to.
  Completer<void>? gate;
  String? updatedUid;
  Map<String, dynamic>? updatedFields;

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update profile',
  }) async {
    final fails = throwOnUpdate;
    if (gate case final held?) {
      throwOnUpdate = false;
      await held.future;
    }
    if (fails) throw Exception('update failed');
    updatedUid = uid;
    updatedFields = Map<String, dynamic>.from(patch.toFieldsJson());
  }
}

class _FakeSettingsSafetyRepository extends Fake implements SafetyRepository {
  int requestDeletionCallCount = 0;
  String? unblockedUserId;
  final unblocked = <String>[];
  Object? unblockError;
  Object? previewError;

  @override
  Future<AccountDeletionPreview?> previewAccountDeletion() async {
    if (previewError case final error?) throw error;
    return const AccountDeletionPreview(closesOrganizers: ['Harbor Club']);
  }

  /// Holds an unblock until the test lets it go.
  Completer<void>? unblockGate;

  @override
  Future<void> requestAccountDeletion() async {
    requestDeletionCallCount += 1;
  }

  @override
  Future<void> unblockUser({required String targetUserId}) async {
    await unblockGate?.future;
    if (unblockError case final error?) throw error;
    unblockedUserId = targetUserId;
    unblocked.add(targetUserId);
  }
}

class _FakeSettingsAuthRepository extends Fake implements AuthRepository {
  int signOutCallCount = 0;

  @override
  Future<void> signOut() async {
    signOutCallCount += 1;
  }
}

class _Forms extends Fake implements FormProfileRepository {
  _Forms({required this.form});

  final bool form;

  @override
  Future<FormProfilePage> list(String uid, {String? cursor}) async =>
      FormProfilePage(
        items: [
          if (form)
            FormProfileSummary(
              responseId: 'sunday-run',
              organizerId: 'lantern-lane',
              formTitle: 'Join the Sunday run',
              organizerName: 'Lantern Lane Social',
              submittedAt: DateTime(2026, 11, 2),
              claimedAt: null,
              cardFieldCount: 0,
            ),
        ],
        nextCursor: null,
      );
}
