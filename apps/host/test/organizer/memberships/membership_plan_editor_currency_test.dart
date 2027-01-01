import 'package:catch_host_app/organizer/memberships/host_membership_plan_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/host_membership_admin_repository.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostMembershipPlanScreen(
          organizerId: 'org_fictional_trail_club',
          currencyCode: currencyCode,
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
    // The price limits it would name are in Indian rupees.
    expect(find.textContaining('₹15,000'), findsNothing);
  });

  testWidgets('an Indian organizer still sees rupees', (tester) async {
    await _pump(tester, 'INR');
    expect(find.text('₹'), findsWidgets);
    expect(find.textContaining('₹15,000'), findsOneWidget);
  });

  testWidgets('a plan saves and closes; a refusal says why and keeps it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(520, 4000);
    addTearDown(tester.view.reset);
    final plans = _Plans();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostMembershipAdminRepositoryProvider.overrideWithValue(plans),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openHostMembershipPlan(
                context,
                organizerId: 'org_fictional_trail_club',
                currencyCode: 'INR',
              ),
              child: const Text('MEMBERSHIPS PAGE'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('MEMBERSHIPS PAGE'));
    await pumpFeatureUi(tester);
    Future<void> type(String key, String text) => tester.enterText(
      find.descendant(
        of: find.byKey(ValueKey<String>(key)),
        matching: find.byType(TextField),
      ),
      text,
    );
    await type('host-membership-plan-name', 'Regulars');
    await type('host-membership-plan-monthly', '900');
    await tester.pump();

    plans.fails = true;
    await tester.tap(find.text('Save plan'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Regulars'), findsOneWidget);

    plans.fails = false;
    await tester.tap(find.text('Save plan'));
    await pumpFeatureUi(tester);
    expect(plans.saved.map((draft) => draft.monthlyPriceInPaise), [
      90000,
      90000,
    ]);
    expect(find.byType(HostMembershipPlanScreen), findsNothing);
  });
}

class _Plans extends Fake implements HostMembershipAdminRepository {
  bool fails = false;
  final saved = <HostMembershipPlanDraft>[];

  @override
  Future<HostMembershipProgramView> program({
    required String organizerId,
    HostMembershipProgramCommand command = HostMembershipProgramCommand.get,
  }) async => const HostMembershipProgramView(
    enabled: true,
    testMode: false,
    billingPause: HostMembershipBillingPauseState.active,
    memberCount: 0,
    routeAccountReady: true,
    feeConfigured: true,
    exists: true,
  );

  @override
  Future<List<HostMembershipPlan>> listPlans(String organizerId) async =>
      const [];

  @override
  Future<List<HostMembershipPlan>> savePlan({
    required String organizerId,
    required HostMembershipPlanDraft draft,
    String? planId,
    int? expectedRevision,
  }) async {
    saved.add(draft);
    if (fails) throw StateError('offline');
    return const [];
  }
}
