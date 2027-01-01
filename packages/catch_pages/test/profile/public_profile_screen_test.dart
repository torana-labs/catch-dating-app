import 'dart:async';

import 'package:catch_kernel/brand.dart';
import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_surface.dart';
import 'package:catch_pages/profile/public_profile_controller.dart';
import 'package:catch_pages/profile/public_profile_screen.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('PublicProfileScreen renders profile skeleton while loading', (
    tester,
  ) async {
    final controller = StreamController<PublicProfile?>();
    addTearDown(controller.close);

    await _pumpPublicProfile(tester, targetStream: controller.stream);
    await tester.pump();

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(ProfileSurfaceSkeleton), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
  });

  testWidgets(
    'PublicProfileScreen keeps initial profile visible while stream loads',
    (tester) async {
      final controller = StreamController<PublicProfile?>();
      final profile = buildPublicProfile(name: 'Riya');
      addTearDown(controller.close);

      await _pumpPublicProfile(
        tester,
        targetStream: controller.stream,
        initialProfile: profile,
      );
      await tester.pump();

      expect(find.byType(PublicProfileBody), findsOneWidget);
      expect(find.byType(ProfileSurfaceSkeleton), findsNothing);
      // The photo card names the person; the bar above it does not.
      expect(find.textContaining('Riya'), findsOneWidget);
    },
  );

  testWidgets('the bar names the person only once their card is out of view', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 700);
    addTearDown(tester.view.reset);
    await _pumpPublicProfile(
      tester,
      targetStream: const Stream.empty(),
      initialProfile: buildPublicProfile(
        name: 'Riya',
        bio: 'A long run, then a longer breakfast. ' * 40,
      ),
    );
    await tester.pump();
    final barName = find.descendant(
      of: find.byType(CatchTopBar),
      matching: find.text('Riya'),
    );
    expect(barName, findsNothing);

    final scroll = find.byKey(ProfileBody.scrollViewKey);
    await tester.drag(scroll, const Offset(0, -40));
    await tester.pump();
    expect(barName, findsNothing);

    await tester.drag(scroll, const Offset(0, -1200));
    await tester.pump();
    expect(barName, findsOneWidget);

    await tester.drag(scroll, const Offset(0, 2000));
    await tester.pump();
    expect(barName, findsNothing);
  });

  testWidgets('your own profile opens editing, and cannot be blocked', (
    tester,
  ) async {
    var edits = 0;
    await _pumpPublicProfile(
      tester,
      targetStream: Stream.value(buildPublicProfile(name: 'Riya')),
      viewerUid: 'runner-1',
      onEditOwn: () => edits++,
    );
    await pumpFeatureUi(tester);

    expect(find.text('Profile preview'), findsOneWidget);
    expect(find.byKey(const ValueKey('public-profile-menu')), findsNothing);
    expect(find.text('Report'), findsNothing);
    await tester.tap(find.text('Edit'));
    expect(edits, 1);
  });

  testWidgets(
    'PublicProfileScreen shows branded empty state when unavailable',
    (tester) async {
      await _pumpPublicProfile(
        tester,
        targetStream: Stream<PublicProfile?>.value(null),
      );
      await pumpFeatureUi(tester);

      expect(find.byType(CatchEmptyState), findsOneWidget);
      expect(
        find.text('This profile is no longer on ${Brand.name}'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a profile that is gone leads back', (tester) async {
    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.value(null),
      includePreviousRoute: true,
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Go back'));
    await pumpFeatureUi(tester);

    expect(find.text('Previous route'), findsOneWidget);
  });

  testWidgets('PublicProfileScreen shows branded error state on load failure', (
    tester,
  ) async {
    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.error(
        StateError('profile stream failed'),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.bySubtype<CatchErrorState>(), findsOneWidget);
    expect(find.text('This profile didn’t load'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('PublicProfileScreen scrolls the page in one vertical scroll', (
    tester,
  ) async {
    int verticalScrolls() => tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .where((state) => state.position.axis == Axis.vertical)
        .length;

    final loading = StreamController<PublicProfile?>();
    addTearDown(loading.close);
    await _pumpPublicProfile(tester, targetStream: loading.stream);
    await tester.pump();
    expect(find.byType(ProfileSurfaceSkeleton), findsOneWidget);
    expect(verticalScrolls(), 1);

    final ready = StreamController<PublicProfile?>();
    addTearDown(ready.close);
    await _pumpPublicProfile(
      tester,
      targetStream: ready.stream,
      initialProfile: buildPublicProfile(name: 'Riya'),
    );
    await tester.pump();
    expect(find.byType(PublicProfileBody), findsOneWidget);
    expect(verticalScrolls(), 1);

    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.value(null),
    );
    await pumpFeatureUi(tester);
    expect(find.byType(CatchEmptyState), findsOneWidget);
    expect(verticalScrolls(), 1);
  });

  testWidgets('PublicProfileScreen report sheet uses shared action rows', (
    tester,
  ) async {
    final profile = buildPublicProfile(name: 'Riya');
    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.value(profile),
    );
    await pumpFeatureUi(tester);

    await tester.tap(findByTooltip('More'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Report'));
    await pumpFeatureUi(tester);

    expect(find.text('Report Riya'), findsOneWidget);
    expect(
      find.byType(CatchMenuRow<PersonReportReason>),
      findsNWidgets(PersonReportReason.values.length),
    );
    expect(find.text('Harassment or abuse'), findsOneWidget);
  });

  testWidgets(
    'PublicProfileScreen reports the selected reason with success feedback',
    (tester) async {
      final safetyRepository = _FakePublicProfileSafetyRepository();
      final profile = buildPublicProfile(name: 'Riya');
      await _pumpPublicProfile(
        tester,
        targetStream: Stream<PublicProfile?>.value(profile),
        safetyRepository: safetyRepository,
      );
      await pumpFeatureUi(tester);

      await tester.tap(findByTooltip('More'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Report'));
      await pumpFeatureUi(tester);
      await tester.ensureVisible(find.text('Fake or misleading profile'));
      await tester.tap(find.text('Fake or misleading profile'));
      await pumpFeatureUi(tester);
      expect(safetyRepository.reportCalls, isEmpty);
      await tester.tap(find.byKey(PersonReportSheet.sendKey));
      await pumpFeatureUi(tester);

      expect(safetyRepository.reportCalls, [
        (targetUserId: 'runner-1', reasonCode: 'fake_profile'),
      ]);
      expect(find.text('Report sent to ${Brand.name}.'), findsOneWidget);
    },
  );

  testWidgets('PublicProfileScreen keeps a report that fails in its sheet', (
    tester,
  ) async {
    final safetyRepository = _FakePublicProfileSafetyRepository(
      failReports: true,
    );
    final profile = buildPublicProfile(name: 'Riya');
    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.value(profile),
      safetyRepository: safetyRepository,
    );
    await pumpFeatureUi(tester);

    await tester.tap(findByTooltip('More'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Report'));
    await pumpFeatureUi(tester);
    await tester.ensureVisible(find.text('Fake or misleading profile'));
    await tester.tap(find.text('Fake or misleading profile'));
    await pumpFeatureUi(tester);
    expect(safetyRepository.reportCalls, isEmpty);
    await tester.tap(find.byKey(PersonReportSheet.sendKey));
    await pumpFeatureUi(tester);

    expect(safetyRepository.reportCalls, [
      (targetUserId: 'runner-1', reasonCode: 'fake_profile'),
    ]);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    expect(find.text('Report sent to ${Brand.name}.'), findsNothing);
  });

  testWidgets(
    'PublicProfileScreen surfaces block mutation failures after confirmation',
    (tester) async {
      final safetyRepository = _FakePublicProfileSafetyRepository(
        failBlocks: true,
      );
      final profile = buildPublicProfile(name: 'Riya');
      await _pumpPublicProfile(
        tester,
        targetStream: Stream<PublicProfile?>.value(profile),
        safetyRepository: safetyRepository,
      );
      await pumpFeatureUi(tester);

      await tester.tap(findByTooltip('More'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Block'));
      await pumpFeatureUi(tester);
      await tester.tap(find.widgetWithText(CatchButton, 'Block'));
      await pumpFeatureUi(tester);

      expect(safetyRepository.blockCalls, ['runner-1']);
      await pumpFeatureUiFor(tester, const Duration(seconds: 30));
      expect(
        find.descendant(
          of: find.byType(CatchDock),
          matching: find.text('Something went wrong. Try again.'),
        ),
        findsOneWidget,
      );
      expect(find.text('You blocked Riya.'), findsNothing);
    },
  );

  testWidgets('blocking shows that it is under way', (tester) async {
    final blocking = Completer<void>();
    await _pumpPublicProfile(
      tester,
      targetStream: Stream<PublicProfile?>.value(
        buildPublicProfile(name: 'Riya'),
      ),
      safetyRepository: _FakePublicProfileSafetyRepository(blocking: blocking),
      includePreviousRoute: true,
    );
    await pumpFeatureUi(tester);
    await tester.tap(findByTooltip('More'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Block'));
    await pumpFeatureUi(tester);
    await tester.tap(find.widgetWithText(CatchButton, 'Block'));
    await pumpFeatureUi(tester);

    expect(findByTooltip('More'), findsNothing);
    expect(
      tester.widget<CatchTopBar>(find.byType(CatchTopBar)).action?.status,
      CatchButtonStatus.loading,
    );
    blocking.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Previous route'), findsOneWidget);
  });

  testWidgets(
    'PublicProfileScreen blocks users with success feedback and route pop',
    (tester) async {
      final safetyRepository = _FakePublicProfileSafetyRepository();
      final profile = buildPublicProfile(name: 'Riya');
      await _pumpPublicProfile(
        tester,
        targetStream: Stream<PublicProfile?>.value(profile),
        safetyRepository: safetyRepository,
        includePreviousRoute: true,
      );
      await pumpFeatureUi(tester);

      await tester.tap(findByTooltip('More'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Block'));
      await pumpFeatureUi(tester);
      await tester.tap(find.widgetWithText(CatchButton, 'Block'));
      await pumpFeatureUi(tester);

      expect(safetyRepository.blockCalls, ['runner-1']);
      expect(find.text('You blocked Riya.'), findsOneWidget);
      expect(find.text('Previous route'), findsOneWidget);
    },
  );
}

Future<void> _pumpPublicProfile(
  WidgetTester tester, {
  required Stream<PublicProfile?> targetStream,
  PublicProfile? initialProfile,
  SafetyRepository? safetyRepository,
  bool includePreviousRoute = false,
  String viewerUid = 'viewer-1',
  VoidCallback? onEditOwn,
}) async {
  final viewer = buildUser(uid: viewerUid, name: 'Viewer');
  final container = ProviderContainer(
    overrides: [
      watchUserProfileProvider.overrideWith((ref) => Stream.value(viewer)),
      watchPublicProfileProvider(
        'runner-1',
      ).overrideWith((ref) => targetStream),
      safetyRepositoryProvider.overrideWithValue(
        safetyRepository ?? _FakePublicProfileSafetyRepository(),
      ),
    ],
  );
  PublicProfileController.blockUserMutation.reset(container);
  PublicProfileController.reportUserMutation.reset(container);
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: includePreviousRoute
            ? null
            : PublicProfileScreen(
                uid: 'runner-1',
                initialProfile: initialProfile,
                onEditOwn: onEditOwn,
              ),
        initialRoute: includePreviousRoute ? '/profile' : null,
        routes: includePreviousRoute
            ? {
                '/': (_) =>
                    const Scaffold(body: Center(child: Text('Previous route'))),
                '/profile': (_) => PublicProfileScreen(
                  uid: 'runner-1',
                  initialProfile: initialProfile,
                ),
              }
            : const <String, WidgetBuilder>{},
      ),
    ),
  );
}

class _FakePublicProfileSafetyRepository extends Fake
    implements SafetyRepository {
  _FakePublicProfileSafetyRepository({
    this.failBlocks = false,
    this.failReports = false,
    this.blocking,
  });

  final bool failBlocks;
  final bool failReports;

  /// Holds the block until it completes.
  final Completer<void>? blocking;
  final reportCalls = <({String targetUserId, String? reasonCode})>[];
  final blockCalls = <String>[];

  @override
  Future<void> reportUser({
    required String targetUserId,
    String source = 'profile',
    String? reasonCode,
    String? contextId,
    String? notes,
  }) async {
    reportCalls.add((targetUserId: targetUserId, reasonCode: reasonCode));
    if (failReports) {
      throw StateError('report failed');
    }
  }

  @override
  Future<void> blockUser({
    required String targetUserId,
    String source = 'profile',
  }) async {
    blockCalls.add(targetUserId);
    await blocking?.future;
    if (failBlocks) {
      throw StateError('block failed');
    }
  }
}
