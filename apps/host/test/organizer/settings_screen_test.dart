import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/settings_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Carries the account checks the old organiser screen account menu had:
// deleting the account with confirmation. A host with no organizer reaches
// this screen from the Organizer tab.

/// Records what the fake controller was asked to do. The notifier itself keeps
/// no public fields, so its whole public API stays on `state`.
class _DeletionCalls {
  int requests = 0;

  /// Why the check before the question fails; null once it answers.
  Object? checkError;
  final completion = Completer<void>();
}

class _DeletionController extends SettingsController {
  _DeletionController(this._calls, {this._preview});

  final _DeletionCalls _calls;
  final AccountDeletionPreview? _preview;

  @override
  Future<AccountDeletionPreview?> previewAccountDeletion() async {
    if (_calls.checkError case final error?) throw error;
    return _preview;
  }

  @override
  Future<void> requestAccountDeletion() {
    _calls.requests++;
    return _calls.completion.future;
  }
}

Future<void> _pump(
  WidgetTester tester, {
  SettingsController Function()? controller,
  List<Organizer> organizers = const [],
  FakeOrganizersRepository? repository,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const OrganizerSettingsScreen()),
      GoRoute(
        path: Routes.startScreen.path,
        builder: (_, _) => const Text('Signed out after deletion'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        hostOperableOrganizersProvider(
          'host-1',
        ).overrideWithValue(AsyncData(organizers)),
        if (repository != null)
          organizersRepositoryProvider.overrideWithValue(repository),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchHostProfileProvider(
          'host-1',
        ).overrideWith((ref) => Stream.value(null)),
        if (controller != null)
          settingsControllerProvider.overrideWith(controller),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (_, child) => CatchNoticeOverlay(child: child!),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _openDeletion(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('settings-row-delete')));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('an owner with a team hands over or closes first', (
    tester,
  ) async {
    final calls = _DeletionCalls();
    await _pump(
      tester,
      controller: () => _DeletionController(calls),
      organizers: [
        buildOrganizer(
          name: 'Driftwood Bay Runners',
          ownerUserId: 'host-1',
          hostUserIds: const ['host-1', 'host-2'],
        ),
      ],
    );
    await _openDeletion(tester);
    expect(
      find.text(
        'You own Driftwood Bay Runners. In ${Brand.storesHostAppName}, hand it '
        'to someone on your team or close it. Then you can delete your account.',
      ),
      findsOneWidget,
    );
    expect(find.text('Delete'), findsNothing);
    expect(calls.requests, 0);
  });

  testWidgets('a check that fails says so and offers to try again', (
    tester,
  ) async {
    final calls = _DeletionCalls()..checkError = StateError('offline');
    await _pump(tester, controller: () => _DeletionController(calls));
    await _openDeletion(tester);
    expect(find.textContaining('Your account wasn’t deleted.'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);

    calls.checkError = null;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.textContaining('Your account wasn’t deleted.'), findsNothing);
    expect(calls.requests, 0);
  });

  testWidgets('what the server says beforehand comes first', (tester) async {
    const refusal =
        'You own Driftwood Bay Runners, which has 1 upcoming event.';
    final calls = _DeletionCalls();
    await _pump(
      tester,
      controller: () => _DeletionController(
        calls,
        preview: const AccountDeletionPreview(refusal: refusal),
      ),
    );
    await _openDeletion(tester);
    expect(find.text(refusal), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.widgetWithText(CatchButton, 'Back'));
    await pumpFeatureUi(tester);
    expect(calls.requests, 0);
  });

  testWidgets('an owner alone reads that it closes before confirming', (
    tester,
  ) async {
    final calls = _DeletionCalls();
    await _pump(
      tester,
      controller: () => _DeletionController(
        calls,
        preview: const AccountDeletionPreview(
          closesOrganizers: ['Driftwood Bay Runners'],
        ),
      ),
    );
    await _openDeletion(tester);
    expect(
      find.textContaining(
        'You’re the only one on Driftwood Bay Runners’s team, so this closes '
        'it too. Its page goes offline.',
      ),
      findsOneWidget,
    );
    expect(calls.requests, 0);
    await tester.tap(find.text('Delete'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(calls.requests, 1);
  });

  testWidgets('why closing failed stays until it works', (tester) async {
    final repository = FakeOrganizersRepository()
      ..closeOrganizerError = StateError('Not now');
    await _pump(
      tester,
      repository: repository,
      organizers: [
        buildOrganizer(
          name: 'Driftwood Bay Runners',
          ownerUserId: 'host-1',
          hostUserIds: const ['host-1'],
        ),
      ],
    );
    final failed = find.textContaining('Something went wrong');
    Future<void> close() async {
      await tester.tap(
        find.byKey(const ValueKey('settings-row-close-organizer')),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Close'));
      await pumpFeatureUi(tester);
    }

    await close();
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(failed, findsOneWidget);
    repository.closeOrganizerError = null;
    await close();
    expect(failed, findsNothing);
    expect(repository.closedOrganizerIds, hasLength(1));
  });

  testWidgets('closing that has to wait says what to do first', (tester) async {
    const refusal =
        'Cancel its upcoming event first, then you can close Driftwood Bay '
        'Runners.';
    await _pump(
      tester,
      repository: FakeOrganizersRepository()
        ..closeOrganizerError = FirebaseFunctionsException(
          code: 'failed-precondition',
          message: refusal,
        ),
      organizers: [
        buildOrganizer(
          name: 'Driftwood Bay Runners',
          ownerUserId: 'host-1',
          hostUserIds: const ['host-1'],
        ),
      ],
    );
    final row = find.byKey(const ValueKey('settings-row-close-organizer'));
    await tester.tap(row);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Close'));
    await pumpFeatureUi(tester);
    expect(find.text(refusal), findsOneWidget);
    // Over the row that was pressed.
    expect(
      tester.getTopLeft(find.text(refusal)).dy,
      lessThan(tester.getTopLeft(row).dy),
    );
  });

  testWidgets('only its owner can close an organizer, after a question', (
    tester,
  ) async {
    const row = ValueKey<String>('settings-row-close-organizer');
    final repository = FakeOrganizersRepository();
    await _pump(
      tester,
      repository: repository,
      organizers: [
        buildOrganizer(
          name: 'Driftwood Bay Runners',
          ownerUserId: 'host-1',
          hostUserIds: const ['host-1'],
        ),
      ],
    );
    await tester.tap(find.byKey(row));
    await pumpFeatureUi(tester);
    expect(find.textContaining('Its page goes offline'), findsOneWidget);
    expect(repository.closedOrganizerIds, isEmpty);
    await tester.tap(find.text('Close'));
    await pumpFeatureUi(tester);
    expect(repository.closedOrganizerIds, hasLength(1));
    expect(find.text('Driftwood Bay Runners is closed.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(
      tester,
      organizers: [
        buildOrganizer(
          hostUserId: 'owner-2',
          ownerUserId: 'owner-2',
          hostUserIds: const ['owner-2', 'host-1'],
        ),
      ],
    );
    expect(find.byKey(row), findsNothing);
  });

  testWidgets('a host with no organizer can cancel account deletion', (
    tester,
  ) async {
    final calls = _DeletionCalls();
    await _pump(tester, controller: () => _DeletionController(calls));
    await _openDeletion(tester);
    expect(find.textContaining('can’t be undone'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(calls.requests, 0);
  });

  testWidgets('deletion needs confirmation, then signs out to the start', (
    tester,
  ) async {
    final calls = _DeletionCalls();
    await _pump(tester, controller: () => _DeletionController(calls));
    await _openDeletion(tester);
    expect(calls.requests, 0);
    await tester.tap(find.text('Delete'));
    // The row shows that it runs until the answer.
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(calls.requests, 1);
    calls.completion.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Signed out after deletion'), findsOneWidget);
  });

  testWidgets('a failed deletion keeps the account screen', (tester) async {
    final calls = _DeletionCalls();
    await _pump(tester, controller: () => _DeletionController(calls));
    await _openDeletion(tester);
    await tester.tap(find.text('Delete'));
    // The row shows that it runs until the answer.
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    calls.completion.completeError(StateError('Deletion unavailable'));
    await pumpFeatureUi(tester);
    expect(find.text('Signed out after deletion'), findsNothing);
    expect(find.byKey(const ValueKey('settings-row-delete')), findsOneWidget);
    expect(find.byType(CatchNotice), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
