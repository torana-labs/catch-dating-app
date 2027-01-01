import 'dart:async';

import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/organizer/page_proof_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_proof_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/organizer/organizer_fixtures.dart';

const _instagram = OrganizerProofOption(
  method: OrganizerProofMethod.instagramMessage,
  target: 'lanternlanesocial',
);
const _luma = OrganizerProofOption(
  method: OrganizerProofMethod.lumaDescription,
  target: 'https://luma.com/lantern-lane',
);

void main() {
  testWidgets('words typed with the switch are saved before the page shows', (
    tester,
  ) async {
    final edits = _Edits(refusals: 0);
    await _pumpEditor(
      tester,
      proof: _Proof(options: const []),
      edits: edits,
      page: lanternLane().copyWith(area: ''),
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('page-edit-area')),
        matching: find.byType(EditableText),
      ),
      'Bandra West',
    );
    await pumpFeatureUi(tester);
    await _switchOnAndSave(tester);
    expect(edits.saves, [
      {'area': 'Bandra West'},
      {'area': 'Bandra West', 'publicListingEnabled': true},
    ]);
    expect(find.text('Organizer tab'), findsOneWidget);
  });

  group('publishing an imported page', () {
    testWidgets('a refused save asks for proof, then goes through by itself', (
      tester,
    ) async {
      final proof = _Proof(options: const [_instagram]);
      final edits = _Edits(refusals: 1);
      final container = await _pumpEditor(tester, proof: proof, edits: edits);

      await _switchOnAndSave(tester);
      expect(find.text('Show this page is yours'), findsOneWidget);
      expect(
        find.byType(CatchLocalizedErrorBanner, skipOffstage: false),
        findsNothing,
        reason: 'needing proof is a step, not an error',
      );

      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      expect(find.text('482173'), findsOneWidget);
      expect(edits.saves, hasLength(1));

      proof.answers.add(
        const OrganizerProofProgress(OrganizerProofStatus.verified),
      );
      await pumpFeatureUi(tester);

      expect(edits.saves, hasLength(2));
      expect(edits.saves.last, {'publicListingEnabled': true});
      expect(find.text('Organizer tab'), findsOneWidget);
      expect(
        container.read(catchNoticeControllerProvider).current?.title,
        'Your page is saved',
      );
    });

    testWidgets('closing the sheet saves nothing and keeps the changes', (
      tester,
    ) async {
      final edits = _Edits(refusals: 1);
      await _pumpEditor(
        tester,
        proof: _Proof(options: const [_instagram]),
        edits: edits,
      );
      await _switchOnAndSave(tester);
      Navigator.of(tester.element(find.byType(OrganizerPageProofSheet))).pop();
      await pumpFeatureUi(tester);

      expect(edits.saves, hasLength(1));
      expect(find.byType(OrganizerPageEditScreen), findsOneWidget);
      final save = tester.widget<CatchButton>(
        find.widgetWithText(CatchButton, 'Save changes'),
      );
      expect(save.onPressed, isNotNull);
    });

    testWidgets('any other refusal still shows as an error', (tester) async {
      await _pumpEditor(
        tester,
        proof: _Proof(options: const [_instagram]),
        edits: _Edits(refusals: 1, reason: 'something_else'),
      );
      await _switchOnAndSave(tester);

      expect(find.byType(OrganizerPageProofSheet), findsNothing);
      expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    });
  });

  group('OrganizerPageProofSheet', () {
    testWidgets('Instagram: names both accounts, copies and opens the chat', (
      tester,
    ) async {
      final proof = _Proof(options: const [_instagram]);
      final copied = <String?>[];
      final opened = <Uri>[];
      await _pumpSheet(tester, proof, copied: copied, opened: opened);

      expect(
        find.text('Send a code from @lanternlanesocial to @catch.demo'),
        findsOneWidget,
      );
      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      expect(
        find.text('Open Instagram as @lanternlanesocial.'),
        findsOneWidget,
      );
      expect(find.text('Use another way'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('page-proof-copy')));
      await tester.tap(find.byKey(const ValueKey('page-proof-open-instagram')));
      await pumpFeatureUi(tester);
      expect(copied, ['482173']);
      expect(opened, [Uri.parse('https://ig.me/m/catch.demo')]);
    });

    testWidgets('what could not be copied or opened says so in the sheet, and '
        'another way starts clean', (tester) async {
      final proof = _Proof(options: const [_instagram, _luma]);
      await _pumpSheet(tester, proof, failing: true);
      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('page-proof-copy')));
      await tester.tap(find.byKey(const ValueKey('page-proof-open-instagram')));
      await pumpFeatureUiFor(tester, const Duration(seconds: 10));
      expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
      expect(find.textContaining('That link didn’t open'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('page-proof-other-way')));
      await pumpFeatureUi(tester);
      expect(find.byType(CatchLocalizedErrorBanner), findsNothing);
      expect(find.textContaining('That link didn’t open'), findsNothing);
    });

    testWidgets('a message from another account says which one to use', (
      tester,
    ) async {
      final proof = _Proof(options: const [_instagram]);
      await _pumpSheet(tester, proof);
      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      proof.answers.add(
        const OrganizerProofProgress(
          OrganizerProofStatus.waiting,
          OrganizerProofRejection.wrongSender,
        ),
      );
      await pumpFeatureUi(tester);

      expect(
        find.textContaining('Send the code from @lanternlanesocial'),
        findsOneWidget,
      );
      expect(find.text('482173'), findsOneWidget);
    });

    testWidgets('a code that runs out offers a new one', (tester) async {
      final proof = _Proof(options: const [_instagram]);
      await _pumpSheet(tester, proof);
      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      await pumpFeatureUiFor(tester, const Duration(minutes: 31));
      expect(find.textContaining('This code has expired'), findsOneWidget);
      expect(find.text('482173'), findsNothing);

      await tester.tap(find.text('Get a new code'));
      await pumpFeatureUi(tester);
      expect(proof.started, hasLength(2));
      expect(find.text('482173'), findsOneWidget);
    });

    testWidgets('losing the answer can be picked up again', (tester) async {
      final proof = _Proof(options: const [_instagram]);
      await _pumpSheet(tester, proof);
      await tester.tap(find.text('Message us on Instagram'));
      await pumpFeatureUi(tester);
      proof.answers.addError(StateError('offline'));
      await pumpFeatureUi(tester);
      expect(find.textContaining('That didn’t work'), findsOneWidget);

      await tester.tap(find.text('Check again'));
      await pumpFeatureUi(tester);
      expect(find.textContaining('That didn’t work'), findsNothing);
      proof.answers.add(
        const OrganizerProofProgress(OrganizerProofStatus.verified),
      );
      await pumpFeatureUi(tester);
      expect(find.text('proven: true'), findsOneWidget);
    });

    testWidgets('Luma: checks on request and says the code is missing', (
      tester,
    ) async {
      final proof = _Proof(options: const [_instagram, _luma]);
      await _pumpSheet(tester, proof);
      expect(
        find.text('Paste a code into the description of luma.com/lantern-lane'),
        findsOneWidget,
      );
      await tester.tap(find.text('Add a code to your Luma calendar'));
      await pumpFeatureUi(tester);
      expect(find.text('catch-482173'), findsOneWidget);

      await tester.tap(find.text('Check my Luma calendar'));
      await pumpFeatureUi(tester);
      expect(
        find.textContaining('The code isn’t on your Luma calendar yet'),
        findsOneWidget,
      );

      proof.calendar = const OrganizerProofProgress(
        OrganizerProofStatus.verified,
      );
      await tester.tap(find.text('Check my Luma calendar'));
      await pumpFeatureUi(tester);
      expect(find.text('proven: true'), findsOneWidget);
    });

    testWidgets('another way goes back to the choices', (tester) async {
      final proof = _Proof(options: const [_instagram, _luma]);
      await _pumpSheet(tester, proof);
      await tester.tap(find.text('Add a code to your Luma calendar'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Use another way'));
      await pumpFeatureUi(tester);
      expect(find.text('Message us on Instagram'), findsOneWidget);
      expect(find.text('catch-482173'), findsNothing);
    });

    testWidgets('with no way to check, says so and how to reach us', (
      tester,
    ) async {
      await _pumpSheet(tester, _Proof(options: const []));
      expect(
        find.textContaining('We can’t check this page from the app yet'),
        findsOneWidget,
      );
    });

    testWidgets('a page proven elsewhere needs nothing more', (tester) async {
      await _pumpSheet(tester, _Proof(options: const [], alreadyDone: true));
      expect(find.text('proven: true'), findsOneWidget);
    });

    for (final (name, size, scale) in [
      ('a narrow phone at 200% text', const Size(320, 640), 2.0),
      ('a tablet', const Size(1024, 1366), 1.0),
    ]) {
      testWidgets('fits $name', (tester) async {
        await _pumpSheet(
          tester,
          _Proof(options: const [_instagram, _luma]),
          size: size,
          textScale: scale,
        );
        await tester.ensureVisible(find.text('Message us on Instagram'));
        await tester.tap(find.text('Message us on Instagram'));
        await pumpFeatureUi(tester);
        expect(find.text('482173'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

Future<void> _switchOnAndSave(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('page-edit-listed')));
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Save changes'));
  await pumpFeatureUi(tester);
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<ProviderContainer> _pumpEditor(
  WidgetTester tester, {
  required _Proof proof,
  required _Edits edits,
  Organizer? page,
}) async {
  _size(tester, const Size(390, 2400));
  addTearDown(proof.dispose);
  final organizer = page ?? lanternLane();
  final router = GoRouter(
    initialLocation: '/page',
    routes: [
      GoRoute(
        path: '/',
        name: Routes.hostOrganizerScreen.name,
        builder: (_, _) => const Text('Organizer tab'),
        routes: [
          GoRoute(
            path: 'page',
            builder: (_, _) =>
                OrganizerPageEditScreen(initialOrganizerId: organizer.id),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      hostOrganizerScopeProvider(organizerId: organizer.id).overrideWithValue((
        scope: HostOrganizerScope(
          uid: organizerOwnerUid,
          organizer: organizer,
          organizers: [organizer],
        ),
        gap: null,
        error: null,
      )),
      hostOrganizerEditControllerProvider.overrideWithValue(edits),
      organizerPageProofRepositoryProvider.overrideWithValue(proof),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: MaterialSdkBridge.builder(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return container;
}

/// Opens the sheet over a page that shows what it closed with.
Future<void> _pumpSheet(
  WidgetTester tester,
  _Proof proof, {
  List<String?>? copied,
  List<Uri>? opened,
  bool failing = false,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  _size(tester, size);
  addTearDown(proof.dispose);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        organizerPageProofRepositoryProvider.overrideWithValue(proof),
        clipboardSetterProvider.overrideWithValue(
          (data) async => failing
              ? throw StateError('no clipboard')
              : copied?.add(data.text),
        ),
        externalUrlLauncherProvider.overrideWithValue((
          uri, {
          mode = LaunchMode.platformDefault,
        }) async {
          opened?.add(uri);
          return !failing;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: MaterialSdkBridge.builder(),
        home: const _Opener(),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpFeatureUi(tester);
}

class _Opener extends StatefulWidget {
  const _Opener();

  @override
  State<_Opener> createState() => _OpenerState();
}

class _OpenerState extends State<_Opener> {
  bool? _proven;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: Column(
      children: [
        Text('proven: $_proven'),
        TextButton(
          onPressed: () async {
            final proven = await showCatchBottomSheet<bool>(
              context: context,
              builder: (_) =>
                  const OrganizerPageProofSheet(organizerId: 'lantern-lane'),
            );
            if (mounted) setState(() => _proven = proven);
          },
          child: const Text('Open'),
        ),
      ],
    ),
  );
}

class _Proof extends Fake implements OrganizerPageProofRepository {
  _Proof({required this.options, this.alreadyDone = false});

  final List<OrganizerProofOption> options;
  final bool alreadyDone;
  final answers = StreamController<OrganizerProofProgress>.broadcast();
  final started = <OrganizerProofMethod>[];
  OrganizerProofProgress calendar = OrganizerProofProgress.waiting;

  @override
  Future<OrganizerProofOptions> fetchOptions(String organizerId) async {
    if (alreadyDone) throw _refusal('import_verification_not_needed');
    return OrganizerProofOptions(
      options: options,
      catchInstagramHandle: 'catch.demo',
    );
  }

  @override
  Future<OrganizerProofAttempt> start({
    required String organizerId,
    required OrganizerProofMethod method,
  }) async {
    started.add(method);
    return OrganizerProofAttempt(
      id: 'attempt-1',
      method: method,
      proofText: method == OrganizerProofMethod.instagramMessage
          ? '482173'
          : 'catch-482173',
      target: options.firstWhere((way) => way.method == method).target,
      catchInstagramHandle: 'catch.demo',
      expiresAt: DateTime.now().add(const Duration(minutes: 30)),
    );
  }

  @override
  Future<OrganizerProofProgress> check(String attemptId) async => calendar;

  @override
  Stream<OrganizerProofProgress> watch(String attemptId) => answers.stream;

  Future<void> dispose() => answers.close();
}

class _Edits extends Fake implements HostOrganizerEditActions {
  _Edits({
    required this.refusals,
    this.reason = 'import_verification_required',
  });

  int refusals;
  final String reason;
  final saves = <Map<String, Object?>>[];

  @override
  Future<void> updateOrganizer({
    required String organizerId,
    required UpdateOrganizerPatch patch,
  }) async {
    saves.add(patch.toFieldsJson());
    if (refusals > 0) {
      refusals -= 1;
      throw _refusal(reason);
    }
  }
}

FirebaseFunctionsException _refusal(String reason) =>
    FirebaseFunctionsException(
      code: 'failed-precondition',
      message: 'server words',
      details: {'reason': reason},
    );
