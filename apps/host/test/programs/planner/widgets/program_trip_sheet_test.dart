import 'package:catch_host_app/programs/planner/widgets/program_trip_sheet.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/planner_fixtures.dart';
import '../planner_test_pump.dart';

void main() {
  final l10n = AppLocalizationsEn();
  Finder key(String name) => find.byKey(ValueKey('host-programme-trip-$name'));

  Future<List<HostProgramTripDecision?>> open(
    WidgetTester tester,
    TransportTripStatus status,
  ) async {
    tester.view.physicalSize = plannerPhone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final trip = plannerTrips.trips.firstWhere((trip) => trip.status == status);
    final decisions = <HostProgramTripDecision?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Builder(
            builder: (context) => CatchButton(
              label: 'Open',
              onPressed: () async => decisions.add(
                await showCatchBottomSheet<HostProgramTripDecision>(
                  context: context,
                  builder: (_) => HostProgramTripSheet(trip: trip),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    return decisions;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await pumpFeatureUi(tester);
  }

  testWidgets('a trip on the road is marked arrived in one tap', (
    tester,
  ) async {
    final decisions = await open(tester, TransportTripStatus.enRoute);
    // Why it doesn't count is asked only once someone says it doesn't.
    expect(find.text(l10n.hostProgramTripsVoidReason), findsNothing);
    await tap(tester, key('arrived'));
    expect(decisions.single!.voidReason, isNull);
    expect(decisions.single!.share, isFalse);
  });

  testWidgets('taking a trip out of the counts asks why first', (tester) async {
    final decisions = await open(tester, TransportTripStatus.enRoute);
    await tap(tester, key('ask-void'));
    expect(key('arrived'), findsNothing);
    await tap(tester, key('void'));
    expect(decisions, isEmpty);

    await tap(tester, key('void-back'));
    expect(key('arrived'), findsOneWidget);

    await tap(tester, key('ask-void'));
    await tester.enterText(find.byType(EditableText), ' Wrong car ');
    await tester.pump();
    await tap(tester, key('void'));
    expect(decisions.single!.voidReason, 'Wrong car');
  });

  testWidgets('a trip that arrived can still be taken out', (tester) async {
    await open(tester, TransportTripStatus.arrived);
    expect(key('arrived'), findsNothing);
    expect(key('share'), findsNothing);
    expect(key('ask-void'), findsOneWidget);
  });
}
