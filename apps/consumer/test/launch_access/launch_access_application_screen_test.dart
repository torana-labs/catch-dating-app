import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_consumer_app/launch_access/launch_access_application_screen.dart';
import 'package:catch_consumer_app/launch_access/launch_access_controller.dart';
import 'package:catch_platform/theme/app_theme.dart';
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
    expect(find.text('Join the next city drop'), findsNothing);
  });

  testWidgets('a guest who is not signed in is asked for a phone first', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [uidProvider.overrideWithValue(const AsyncData(null))],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LaunchAccessApplicationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('launch-access-verify-phone')),
      findsOneWidget,
    );
    expect(findByTooltip('Back'), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsNothing);
  });

  for (final (status, title) in [
    (LaunchAccessApplicationStatus.paused, 'Under review'),
    (LaunchAccessApplicationStatus.invited, 'Invited'),
  ]) {
    testWidgets('a ${status.name} application says where it stands', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData('runner-1')),
            watchLaunchAccessApplicationProvider('runner-1').overrideWithValue(
              AsyncData(
                LaunchAccessApplication(
                  uid: 'runner-1',
                  status: status,
                  city: 'in-mh-mumbai',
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

      expect(find.text(title), findsOneWidget);
      expect(find.text('Your application is saved.'), findsOneWidget);
      expect(find.byType(CatchEmptyState), findsNothing);
    });
  }

  testWidgets('launch access form uses CatchField toggle for host interest', (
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

    expect(find.text('Join the next city drop'), findsOneWidget);
    expect(_fieldToggle('I might host'), findsOneWidget);
    expect(container.read(launchAccessControllerProvider).wantsToHost, isFalse);

    await tester.ensureVisible(_fieldToggle('I might host'));
    await tester.pump();
    await tester.tap(_fieldToggle('I might host'));
    await tester.pump();

    expect(container.read(launchAccessControllerProvider).wantsToHost, isTrue);
  });
}

Finder _fieldToggle(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is CatchField && widget.title == label,
  );
}
