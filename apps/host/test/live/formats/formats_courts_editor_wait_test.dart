import 'dart:async';

import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_sheet.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_screen.dart';
import 'package:catch_host_app/live/formats/formats_courts_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_preference.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/formats_captures.dart';
import '../../support/live/formats_fixtures.dart';

class _Live extends EventSuccessController {
  _Live(this.sent);

  final Completer<void> sent;

  @override
  Future<void> publishGuidedRotationRound({
    required String eventId,
    required int roundIndex,
    required int expectedRevision,
    required bool confirmed,
  }) => sent.future;
}

/// The plan's revision the board shows.
class _Revision extends Notifier<int> {
  @override
  int build() => 7;

  void moveUp() => state++;
}

final _revision = NotifierProvider<_Revision, int>(_Revision.new);

HostFormatsCourtsState _board(int revision) => hostFormatsCourtsState(
  plan: courtsPlan(revision: revision),
  assignments: courtsAssignments(),
  drafts: const [],
  attendees: formatsAttendees(courtsEvent),
);

/// Sends a round and asks for the editor while it is on its way.
Future<(Completer<void>, ProviderContainer)> _askWhileSending(
  WidgetTester tester, {
  Stream<List<EventSuccessPreference>>? preferences,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sent = Completer<void>();
  final container = ProviderContainer(
    overrides: [
      hostFormatsCourtsControllerProvider(
        courtsEvent,
      ).overrideWith((ref) => _board(ref.watch(_revision))),
      hostFormatsCourtsSetupControllerProvider(courtsEvent).overrideWithValue(
        hostFormatsCourtsSetupState(
          plan: courtsPlan(round: -1),
          eventMinutes: 120,
          players: 22,
          assignments: courtsAssignments(),
        ),
      ),
      eventSuccessControllerProvider.overrideWith(() => _Live(sent)),
      watchEventSuccessRotationAssignmentsProvider(
        courtsEvent.id,
      ).overrideWith((ref) => Stream.value(courtsAssignments())),
      watchEventSuccessPreferencesProvider(
        courtsEvent.id,
      ).overrideWith((ref) => preferences ?? Stream.value(const [])),
      eventSuccessAssignmentPeerProfilesProvider.overrideWith(
        (ref, key) async => const [],
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: hostFormatsCourtsCapture(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  final l10n = await AppLocalizations.delegate.load(const Locale('en'));
  await tester.tap(find.text(l10n.hostFormatsRotateNow));
  await pumpFeatureUi(tester);
  await tester.tap(find.text(l10n.hostFormatsRotateConfirm));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  expect(_waiting(tester), isFalse);
  await tester.tap(find.text('Change the pairs'));
  await tester.pump();
  expect(_waiting(tester), isTrue);
  return (sent, container);
}

bool _waiting(WidgetTester tester) => tester
    .widgetList<CatchSection>(find.byType(CatchSection))
    .any((section) => section.action?.busy ?? false);

void main() {
  testWidgets('the editor opens once the round is on the board', (
    tester,
  ) async {
    final (sent, container) = await _askWhileSending(tester);
    sent.complete();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(find.byType(EventSuccessRotationOverrideSheet), findsNothing);

    container.read(_revision.notifier).moveUp();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(find.byType(EventSuccessRotationOverrideSheet), findsOneWidget);
    expect(_waiting(tester), isFalse);
  });

  testWidgets('the editor does not open over the page gone to meanwhile', (
    tester,
  ) async {
    final (sent, container) = await _askWhileSending(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.hostFormatsCourtsSetUp));
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(find.byType(HostFormatsCourtsSetupScreen), findsOneWidget);

    sent.complete();
    await tester.pump();
    container.read(_revision.notifier).moveUp();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(find.byType(EventSuccessRotationOverrideSheet), findsNothing);
  });

  testWidgets('nor while it still reads who opted out', (tester) async {
    final preferences = StreamController<List<EventSuccessPreference>>();
    addTearDown(preferences.close);
    final (sent, container) = await _askWhileSending(
      tester,
      preferences: preferences.stream,
    );
    sent.complete();
    await tester.pump();
    container.read(_revision.notifier).moveUp();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(_waiting(tester), isTrue);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.hostFormatsCourtsSetUp));
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    preferences.add(const []);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(find.byType(HostFormatsCourtsSetupScreen), findsOneWidget);
    expect(find.byType(EventSuccessRotationOverrideSheet), findsNothing);
  });
}
