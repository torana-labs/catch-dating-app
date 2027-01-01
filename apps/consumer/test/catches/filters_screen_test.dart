import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/catches/filters_controller.dart';
import 'package:catch_consumer_app/catches/filters_screen.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('other filters wait for the save on its way, and are saved', () async {
    final repository = _GatedFiltersUserProfileRepository();
    final container = ProviderContainer(
      overrides: [
        userProfileRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    addTearDown(container.dispose);
    container.listen(filtersControllerProvider, (_, _) {});
    final notifier = container.read(filtersControllerProvider.notifier);
    Future<void> save(int min, int max, String gender) => notifier.saveFilters(
      uid: 'runner-1',
      minAgePreference: min,
      maxAgePreference: max,
      interestedInGenders: [gender],
    );

    final first = save(20, 30, 'woman');
    await flushTestEventQueue();
    final same = save(20, 30, 'woman');
    final other = save(40, 50, 'man');
    await flushTestEventQueue();

    expect(identical(first, same), isTrue);
    expect(repository.updateCallCount, 1);

    repository.gate.complete();
    await Future.wait([first, same, other]);
    expect(repository.updateCallCount, 2);
    expect(repository.updatedFields?['minAgePreference'], 40);
  });

  testWidgets('skeletonizes the real filter controls while profile loads', (
    tester,
  ) async {
    final profileController = StreamController<UserProfile?>();
    addTearDown(profileController.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          watchUserProfileProvider.overrideWith(
            (ref) => profileController.stream,
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const FiltersScreen()),
      ),
    );
    await tester.pump();

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.text('Filters'), findsOneWidget);
    expect(find.byType(FiltersBody), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(SwipeKeys.ageRangeSlider), findsOneWidget);
    expect(find.byType(CatchChip), findsNWidgets(Gender.values.length));
  });

  testWidgets('offers to finish a profile that is not set up', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const FiltersScreen()),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.text('Your profile isn’t set up yet'), findsOneWidget);
    expect(find.text('Finish your profile'), findsOneWidget);
    expect(find.byKey(SwipeKeys.ageRangeSlider), findsNothing);
  });

  testWidgets('saves filters through the controller mutation and pops', (
    tester,
  ) async {
    final repository = _FakeFiltersUserProfileRepository();
    final user = buildUser().copyWith(
      interestedInGenders: const [Gender.woman],
      minAgePreference: 18,
      maxAgePreference: 99,
    );

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/filters'),
              child: const Text('Open filters'),
            ),
          ),
        ),
        GoRoute(
          path: '/filters',
          builder: (context, state) => const FiltersScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(user.uid)),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
          userProfileRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );

    await tester.tap(find.text('Open filters'));
    await pumpFeatureUi(tester);
    expect(find.text('Pace range'), findsNothing);
    expect(find.text('Event type'), findsNothing);
    expect(find.text('18 – 60+'), findsOneWidget);
    expect(find.byKey(SwipeKeys.ageRangeSlider), findsOneWidget);
    expect(find.byType(CatchRangeInput), findsOneWidget);
    expect(find.byType(CatchChip), findsNWidgets(Gender.values.length));
    expect(
      _chipSelected(
        tester,
        find.byKey(SwipeKeys.genderFilterChip(Gender.woman.name)),
      ),
      isTrue,
    );

    await tester.tap(find.byKey(SwipeKeys.genderFilterChip(Gender.man.name)));
    tester
        .widget<CatchRangeInput>(find.byKey(SwipeKeys.ageRangeSlider))
        .onChanged!(const RangeValues(20, 60));
    await tester.pump();
    expect(find.text('20 – 60+'), findsOneWidget);
    expect(
      _chipSelected(
        tester,
        find.byKey(SwipeKeys.genderFilterChip(Gender.man.name)),
      ),
      isTrue,
    );

    final applyButton = tester.widget<CatchButton>(
      find.byKey(SwipeKeys.applyFiltersButton),
    );
    expect(applyButton.variant, CatchButtonVariant.primary);

    await tester.tap(find.byKey(SwipeKeys.applyFiltersButton));
    await pumpFeatureUi(tester);

    expect(find.text('Open filters'), findsOneWidget);
    expect(repository.updatedUid, 'runner-1');
    expect(repository.updatedFields, {
      'minAgePreference': 20,
      'maxAgePreference': 99,
      'interestedInGenders': ['woman', 'man'],
    });
  });

  testWidgets(
    'while filters save, nothing else changes and no tap is lost in it',
    (tester) async {
      final repository = _GatedFiltersUserProfileRepository();
      final user = buildUser().copyWith(
        interestedInGenders: const [Gender.woman],
        minAgePreference: 18,
        maxAgePreference: 99,
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/filters'),
                child: const Text('Open filters'),
              ),
            ),
          ),
          GoRoute(
            path: '/filters',
            builder: (context, state) => const FiltersScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(user.uid)),
            watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
            userProfileRepositoryProvider.overrideWith((ref) => repository),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.tap(find.text('Open filters'));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(SwipeKeys.genderFilterChip(Gender.man.name)));
      await tester.tap(find.byKey(SwipeKeys.applyFiltersButton));
      await tester.pump();

      expect(repository.updateCallCount, 1);
      expect(
        tester.widget<PopScope<dynamic>>(find.byType(PopScope)).canPop,
        isFalse,
      );
      CatchChip man() => tester.widget<CatchChip>(
        find.byKey(SwipeKeys.genderFilterChip(Gender.man.name)),
      );
      expect(man().enabled, isTrue);
      expect(man().selected, isTrue);
      await tester.tap(find.byKey(SwipeKeys.genderFilterChip(Gender.man.name)));
      tester.widget<CatchTopBar>(find.byType(CatchTopBar)).action!.onPressed!();
      await tester.pump();
      expect(man().selected, isTrue);
      tester.widget<CatchTopBar>(find.byType(CatchTopBar)).back!.onPressed!();
      await tester.pump();
      expect(find.byType(FiltersScreen), findsOneWidget);

      await tester.tap(find.byKey(SwipeKeys.applyFiltersButton));
      await tester.pump();
      expect(repository.updateCallCount, 1);

      repository.gate.complete();
      await pumpFeatureUi(tester);
      expect(find.text('Open filters'), findsOneWidget);
    },
  );

  testWidgets('a save that fails says so over Apply until something changes', (
    tester,
  ) async {
    final user = buildUser();
    final repository = _GatedFiltersUserProfileRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(user.uid)),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
          userProfileRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const FiltersScreen()),
      ),
    );
    await pumpFeatureUi(tester);
    final chip = find.byKey(SwipeKeys.genderFilterChip(Gender.nonBinary.name));
    await tester.tap(chip);
    await tester.pump();
    await tester.tap(find.byKey(SwipeKeys.applyFiltersButton));
    repository.gate.completeError(StateError('offline'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));

    final notice = find.descendant(
      of: find.byType(CatchDock),
      matching: find.byType(CatchNotice),
    );
    expect(notice, findsOneWidget);
    await tester.tap(chip);
    await tester.pump();
    expect(notice, findsNothing);
  });
}

bool _chipSelected(WidgetTester tester, Finder chip) {
  final semantics = tester.widget<Semantics>(
    find
        .descendant(
          of: chip,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.selected != null,
          ),
        )
        .first,
  );
  return semantics.properties.selected!;
}

class _FakeFiltersUserProfileRepository extends Fake
    implements UserProfileRepository {
  String? updatedUid;
  Map<String, dynamic>? updatedFields;

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update_profile',
  }) async {
    updatedUid = uid;
    updatedFields = Map<String, dynamic>.from(patch.toFieldsJson());
  }
}

class _GatedFiltersUserProfileRepository extends Fake
    implements UserProfileRepository {
  final gate = Completer<void>();
  int updateCallCount = 0;
  Map<String, dynamic>? updatedFields;

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update_profile',
  }) async {
    updateCallCount += 1;
    updatedFields = Map<String, dynamic>.from(patch.toFieldsJson());
    await gate.future;
  }
}
