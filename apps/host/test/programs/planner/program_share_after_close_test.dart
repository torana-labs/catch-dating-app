import 'dart:async';

import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/planner_storage_fixtures.dart';

// The planner's "send to hotels" and "share with family" issue a web link,
// then open the share sheet. A link that lands after the screen closed opens
// no share sheet and throws nothing; one that lands while the screen is open
// is shared.

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a refused decision names the guest once their ID is closed', (
    tester,
  ) async {
    final probe = await _Probe.open(
      tester,
      plannerIdTrackerCapture(),
      [],
      const Size(390, 2400),
    );
    await tester.tap(_key('host-programme-id-accept'));
    await tester.pump();
    expect(probe.decisions, 1);
    await tester.tap(findByTooltip('IDs for the hotels'));
    await tester.pump();
    probe.decision.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(
      find.descendant(
        of: find.byType(CatchNotice),
        matching: find.text('Kamla Mehra'),
      ),
      findsOneWidget,
    );
  });

  for (final (name, screen, choose, button, size) in [
    (
      'ID tracker send to hotels',
      plannerIdTrackerCapture,
      // With two hotels, sending waits for one to be chosen.
      [
        find.byKey(const ValueKey<String>('host-programme-ids-hotel')),
        find.text('Lakeview Haveli 162'),
      ],
      find.byKey(const ValueKey<String>('host-programme-ids-send')),
      plannerDesktopSize,
    ),
    for (final (window, size) in [
      ('a wide window', plannerDesktopSize),
      ('a phone', const Size(390, 844)),
    ])
      (
        'share with family on $window',
        plannerGuestsCapture,
        [find.byKey(const ValueKey<String>('host-programme-more'))],
        find.text('Share with the family'),
        size,
      ),
  ]) {
    group(name, () {
      testWidgets('shares the link while the screen is open', (tester) async {
        final probe = await _Probe.open(tester, screen(), choose, size);
        await tester.tap(button);
        await tester.pump();
        expect(probe.links, 1);

        probe.link.complete((token: 'link-token', expiresAt: _expires));
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(probe.shared, hasLength(1));
        expect(probe.shared.single, contains('link-token'));
        await pumpFeatureUiFor(tester, const Duration(minutes: 1));
      });

      testWidgets('a link that lands after the screen closes opens no share '
          'sheet', (tester) async {
        final probe = await _Probe.open(tester, screen(), choose, size);
        await tester.tap(button);
        await tester.pump();
        expect(probe.links, 1);

        await probe.close();
        probe.link.complete((token: 'link-token', expiresAt: _expires));
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(probe.shared, isEmpty);
        await pumpFeatureUiFor(tester, const Duration(minutes: 1));
      });
    });
  }
}

final _expires = DateTime(2026, 12, 2);

Finder _key(String value) => find.byKey(ValueKey<String>(value));

class _Probe {
  _Probe._(this.tester);

  final WidgetTester tester;
  final link = Completer<({String token, DateTime expiresAt})>();
  final shared = <String>[];
  var links = 0;
  final decision = Completer<ProgramGuestIdResult>();
  var decisions = 0;
  late final ProviderContainer container;

  static Future<_Probe> open(
    WidgetTester tester,
    Widget screen,
    List<Finder> choose,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final probe = _Probe._(tester);
    probe.container = ProviderContainer(
      overrides: [
        ...plannerCaptureOverrides(),
        programIdTrackerProvider(
          plannerProgramId,
          'haveli',
        ).overrideWith((ref) async => plannerIdTracker),
        hostProgramPlannerCommandsProvider.overrideWith(() => _Commands(probe)),
        externalShareControllerProvider.overrideWithValue(
          ExternalShareController((params) async {
            probe.shared.add(params.text ?? '');
          }),
        ),
      ],
    );
    addTearDown(probe.container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: probe.container,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    for (final step in choose) {
      await tester.tap(step);
      await pumpFeatureUi(tester);
    }
    return probe;
  }

  Future<void> close() => tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const SizedBox()),
  );
}

class _Commands extends HostProgramPlannerCommands {
  _Commands(this.probe);

  final _Probe probe;

  @override
  Future<ProgramGuestIdResult> decideGuestId({
    required String programId,
    required ProgramIdTrackerRow row,
    required ProgramGuestIdDecision decision,
    required String requestId,
  }) {
    probe.decisions++;
    return probe.decision.future;
  }

  @override
  Future<({String token, DateTime expiresAt})> issueWebLink({
    required String programId,
    required ProgramWebLinkKind kind,
    required String subjectId,
  }) {
    probe.links++;
    return probe.link.future;
  }
}
