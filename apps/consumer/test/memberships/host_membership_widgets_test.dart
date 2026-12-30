import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_pages/memberships/host_membership_plans_section.dart';
import 'package:catch_pages/memberships/host_membership_upsell_banner.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_event_facts.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light,
    builder: catchNoticeOverlayBuilder,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  group('MyMembershipsList', () {
    testWidgets('shows savings and the actions the status allows', (
      tester,
    ) async {
      final actions = <HostMembershipAction>[];
      final state = MyMembershipsState.from(
        memberships: [testMembership(savedInPaise: 50000)],
      );
      await tester.pumpWidget(
        _wrap(
          MyMembershipsList(
            state: state,
            now: testNow,
            onAction: (_, action) => actions.add(action),
          ),
        ),
      );
      await pumpFeatureUi(tester);

      expect(find.text('Sunday Runners'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Saved so far'), findsOneWidget);
      expect(find.textContaining('500'), findsWidgets);
      expect(
        find.byKey(const ValueKey('host-membership-resume-$testMembershipId')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('host-membership-pause-$testMembershipId')),
      );
      await tester.tap(
        find.byKey(
          const ValueKey('host-membership-cancelAtPeriodEnd-$testMembershipId'),
        ),
      );
      expect(actions, [
        HostMembershipAction.pause,
        HostMembershipAction.cancelAtPeriodEnd,
      ]);
    });

    testWidgets('a change on its way spins its own button and holds the rest', (
      tester,
    ) async {
      final actions = <HostMembershipAction>[];
      final state = MyMembershipsState.from(
        memberships: [testMembership(savedInPaise: 50000)],
      );
      await tester.pumpWidget(
        _wrap(
          MyMembershipsList(
            state: state,
            now: testNow,
            pendingChange: (
              membershipId: testMembershipId,
              action: HostMembershipAction.pause,
            ),
            onAction: (_, action) => actions.add(action),
          ),
        ),
      );
      await tester.pump();

      CatchButton button(String action) => tester.widget<CatchButton>(
        find.byKey(ValueKey('host-membership-$action-$testMembershipId')),
      );
      expect(button('pause').status, CatchButtonStatus.loading);
      expect(button('cancelAtPeriodEnd').status, CatchButtonStatus.idle);
      expect(button('pause').onPressed, isNull);
      expect(button('cancelAtPeriodEnd').onPressed, isNull);
      expect(actions, isEmpty);
    });

    testWidgets('explains a host billing pause and offers no actions', (
      tester,
    ) async {
      final state = MyMembershipsState.from(
        memberships: [
          testMembership(
            status: 'paused',
            pause: {'initiator': 'host', 'pausedAtMillis': 1},
          ),
        ],
      );
      await tester.pumpWidget(
        _wrap(
          MyMembershipsList(state: state, now: testNow, onAction: (_, _) {}),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Paused by organizer'), findsOneWidget);
      expect(find.text('Billing paused by the organizer'), findsOneWidget);
      expect(find.text('Resume membership'), findsNothing);
    });

    testWidgets('memberships that can’t load are never called empty', (
      tester,
    ) async {
      var reads = 0;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          observers: [FailedReadRecorder()],
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('member')),
            watchMyHostMembershipsProvider('member').overrideWith((ref) {
              reads++;
              return Stream<List<HostMembership>>.error(StateError('offline'));
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MyMembershipsScreen(),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('We couldn’t load your memberships'), findsOneWidget);
      expect(find.text('No memberships yet'), findsNothing);
      final before = reads;
      await tester.tap(find.text('Try again'));
      await pumpFeatureUi(tester);
      expect(reads, greaterThan(before));
    });

    testWidgets('renders an empty state', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            height: 600,
            child: MyMembershipsList(
              state: MyMembershipsState.from(memberships: const []),
              now: testNow,
              onAction: (_, _) {},
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('No memberships yet'), findsOneWidget);
    });
  });

  group('HostMembershipUpsellBanner', () {
    testWidgets('names the plan and opens it', (tester) async {
      var joined = false;
      await tester.pumpWidget(
        _wrap(
          HostMembershipUpsellBanner(
            offer: const HostMembershipEventOffer(
              planId: testPlanId,
              planName: 'Sunday Runners',
              interval: HostMembershipInterval.monthly,
              planPriceInPaise: 49900,
              memberPriceInPaise: 0,
              savingsInPaise: 50000,
              unlocksAccess: false,
            ),
            currency: 'INR',
            onJoin: () => joined = true,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Free with a membership'), findsOneWidget);
      expect(find.textContaining('Join Sunday Runners'), findsOneWidget);
      await tester.tap(find.text('See membership'));
      expect(joined, isTrue);
    });
  });

  group('HostMembershipPlansList', () {
    testWidgets('lists plans and marks the current one', (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(
        _wrap(
          HostMembershipPlansList(
            plans: [testPlan()],
            currentMembership: null,
            currency: 'INR',
            onOpenPlan: (plan) => opened.add(plan.id),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Memberships'), findsOneWidget);
      expect(find.textContaining('Events included'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('host-membership-plan-$testPlanId')),
      );
      expect(opened, [testPlanId]);

      await tester.pumpWidget(
        _wrap(
          HostMembershipPlansList(
            plans: [testPlan()],
            currentMembership: testMembership(),
            currency: 'INR',
            onOpenPlan: (plan) => opened.add(plan.id),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Your plan'), findsOneWidget);
    });
  });
}
