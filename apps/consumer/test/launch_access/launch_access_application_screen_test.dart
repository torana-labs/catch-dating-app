import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_consumer_app/launch_access/launch_access_application_screen.dart';
import 'package:catch_consumer_app/launch_access/launch_access_controller.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('launch access keeps form-shaped skeleton while loading', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchLaunchAccessApplicationProvider(
            'runner-1',
          ).overrideWith((ref) => const Stream.empty()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LaunchAccessApplicationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(findByTooltip('Back'), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.textContaining('opens in your city'), findsNothing);
  });

  testWidgets('joining as a host says so once', (tester) async {
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        watchLaunchAccessApplicationProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LaunchAccessApplicationScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(container.read(launchAccessControllerProvider).wantsToHost, isFalse);

    await tester.tap(find.text('Both'));
    await tester.pump();

    expect(container.read(launchAccessControllerProvider).wantsToHost, isTrue);
    expect(find.text('I might host'), findsNothing);
  });

  testWidgets('the application is two pages and back returns to the first', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        watchLaunchAccessApplicationProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LaunchAccessApplicationScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Step 1 of 2'), findsOneWidget);
    expect(find.text('Best times'), findsNothing);

    // The first page has to be answered before the second opens.
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Choose your city'), findsOneWidget);
    expect(find.text('Choose at least one event type'), findsOneWidget);

    final draft = container.read(launchAccessControllerProvider.notifier)
      ..setCity('in-mh-mumbai');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Step 1 of 2'), findsOneWidget);

    draft.setEventTypes({LaunchAccessEventType.coffee});
    await tester.pump();
    expect(find.text('Choose at least one event type'), findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Step 2 of 2'), findsOneWidget);
    await tester.tap(find.text('Submit application'));
    await tester.pump();
    expect(find.text('Choose at least one time'), findsOneWidget);
    draft.setAvailabilityWindows({
      LaunchAccessAvailabilityWindow.weekdayEvenings,
    });
    await tester.pump();
    expect(find.text('Choose at least one time'), findsNothing);

    await tester.tap(findByTooltip('Back'));
    await tester.pump();
    expect(find.text('Step 1 of 2'), findsOneWidget);
  });

  testWidgets('a saved application fills both pages', (tester) async {
    final container = await _pumpForm(
      tester,
      application: _application(why: 'I want to meet people on a run.'),
    );
    expect(find.text('CaTcH-5'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await pumpFeatureUi(tester);
    expect(find.text('I want to meet people on a run.'), findsOneWidget);
    expect(container.read(launchAccessControllerProvider).city, 'in-mh-mumbai');
  });

  testWidgets('a short reason says so, and only until it is long enough', (
    tester,
  ) async {
    final repository = _Repository();
    await _pumpForm(
      tester,
      application: _application(why: 'Hi'),
      repository: repository,
    );
    await tester.tap(find.text('Next'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Update application'));
    await pumpFeatureUi(tester);
    expect(repository.sent, isEmpty);
    expect(find.text('Tell us a little more.'), findsOneWidget);

    await tester.enterText(find.text('Hi'), 'I want to meet people on a run.');
    await pumpFeatureUi(tester);
    expect(find.text('Tell us a little more.'), findsNothing);
  });

  testWidgets('words typed while it is sent are kept for the next try', (
    tester,
  ) async {
    const first = 'I want to meet people on a run.';
    final repository = _Repository()..sending = Completer<void>();
    final container = await _pumpForm(
      tester,
      application: _application(why: first),
      repository: repository,
    );
    await tester.tap(find.text('Next'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Update application'));
    await tester.pump();
    await tester.enterText(find.text(first), '$first Or at a quiz.');
    await tester.pump();
    repository.sending!.completeError(StateError('offline'));
    await pumpFeatureUi(tester);

    expect(repository.sent.single.whyCatch, first);
    expect(
      container.read(launchAccessControllerProvider).whyCatch,
      '$first Or at a quiz.',
    );
    expect(find.byType(CatchNotice), findsOneWidget);
  });

  testWidgets('an approved person is told once and finds events', (
    tester,
  ) async {
    final now = DateTime(2026, 7);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchLaunchAccessApplicationProvider('runner-1').overrideWith(
            (ref) => Stream.value(
              LaunchAccessApplication(
                uid: 'runner-1',
                status: LaunchAccessApplicationStatus.approvedForProfile,
                city: 'in-mh-mumbai',
                eventTypes: const [LaunchAccessEventType.coffee],
                availabilityWindows: const [
                  LaunchAccessAvailabilityWindow.weekdayEvenings,
                ],
                createdAt: now,
                submittedAt: now,
                updatedAt: now,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LaunchAccessApplicationScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('You’re in'), findsOneWidget);
    expect(find.text('Apply to join'), findsNothing);
    expect(find.text('Find events'), findsOneWidget);
  });
}

LaunchAccessApplication _application({required String why}) {
  final now = DateTime(2026, 7);
  return LaunchAccessApplication(
    uid: 'runner-1',
    city: 'in-mh-mumbai',
    eventTypes: const [LaunchAccessEventType.coffee],
    availabilityWindows: const [LaunchAccessAvailabilityWindow.weekdayEvenings],
    inviteCode: 'CaTcH-5',
    whyCatch: why,
    createdAt: now,
    submittedAt: now,
    updatedAt: now,
  );
}

Future<ProviderContainer> _pumpForm(
  WidgetTester tester, {
  required LaunchAccessApplication application,
  _Repository? repository,
}) async {
  final container = ProviderContainer(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('runner-1')),
      watchLaunchAccessApplicationProvider(
        'runner-1',
      ).overrideWith((ref) => Stream.value(application)),
      launchAccessRepositoryProvider.overrideWithValue(
        repository ?? _Repository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const LaunchAccessApplicationScreen(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return container;
}

class _Repository extends Fake implements LaunchAccessRepository {
  final sent = <LaunchAccessApplicationDraft>[];
  Completer<void>? sending;

  @override
  Future<void> submitApplication({
    required String uid,
    required LaunchAccessApplicationDraft draft,
  }) async {
    sent.add(draft);
    await sending?.future;
  }
}
