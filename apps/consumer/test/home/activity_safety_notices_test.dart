import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/home/activity_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_safety/data/safety_notice_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

SafetyNotice _notice({
  required String id,
  required String title,
  String? actionId,
  bool appealable = false,
}) => SafetyNotice(
  id: id,
  kind: SafetyNoticeKind.restriction,
  title: title,
  body: 'You can’t book events for 7 days.',
  actionId: actionId,
  appealable: appealable,
  createdAt: DateTime(2026, 11, 20),
  readAt: null,
);

Future<void> _pump(
  WidgetTester tester, {
  required List<SafetyNotice> notices,
  ValueChanged<SafetyNotice>? onAppeal,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ActivityScreenBody(
            value: const AsyncData([]),
            now: DateTime(2026, 11, 21),
            onRetry: () {},
            onSignIn: () {},
            onFindEvents: () {},
            onOpen: (_) {},
            notices: notices,
            onAppeal: onAppeal,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('From Catch lists notices and offers Appeal only where it '
      'can be appealed', (tester) async {
    final appealed = <String>[];
    await _pump(
      tester,
      notices: [
        _notice(
          id: 'restricted',
          title: 'Your account is restricted',
          actionId: 'action-12345',
          appealable: true,
        ),
        _notice(id: 'warned', title: 'A warning from Catch'),
      ],
      onAppeal: (notice) => appealed.add(notice.id),
    );

    expect(
      find.byKey(const ValueKey<String>('activity-safety-notices')),
      findsOneWidget,
    );
    expect(find.text('Your account is restricted'), findsOneWidget);
    expect(find.text('A warning from Catch'), findsOneWidget);
    expect(find.text('Appeal'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('activity-safety-notice-warned')),
        matching: find.text('Appeal'),
      ),
      findsNothing,
    );

    await tester.tap(find.text('Appeal'));
    expect(appealed, ['restricted']);
  });

  testWidgets('no notices hides From Catch', (tester) async {
    await _pump(tester, notices: const []);
    expect(
      find.byKey(const ValueKey<String>('activity-safety-notices')),
      findsNothing,
    );
  });

  testWidgets('notices that did not load are said, not called nothing new', (
    tester,
  ) async {
    Stream<List<SafetyNotice>> notices = Stream.error(StateError('refused'));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWithValue(const AsyncData('guest')),
          watchActivityNotificationsProvider(
            'guest',
          ).overrideWith((_) => Stream.value(const [])),
          watchSafetyNoticesProvider('guest').overrideWith((_) => notices),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ActivityScreen(),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Notices from ${Brand.name} didn’t load'), findsOneWidget);
    expect(find.text('Nothing new'), findsNothing);

    notices = Stream.value(const []);
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Notices from ${Brand.name} didn’t load'), findsNothing);
    expect(find.text('Nothing new'), findsOneWidget);
  });
}
