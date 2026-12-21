import 'package:catch_host_app/organizer/memberships/host_membership_plan_editor_sheet.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, String currencyCode) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(520, 4000);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HostMembershipPlanEditorSheet(
              organizerId: 'org_fictional_trail_club',
              currencyCode: currencyCode,
            ),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('price fields show the organizer market currency', (
    tester,
  ) async {
    await _pump(tester, 'NPR');
    expect(find.text('₹'), findsNothing);
    expect(find.text('Rs'), findsWidgets);
  });

  testWidgets('an Indian organizer still sees rupees', (tester) async {
    await _pump(tester, 'INR');
    expect(find.text('₹'), findsWidgets);
  });
}
