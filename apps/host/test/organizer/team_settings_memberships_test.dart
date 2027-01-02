import 'package:catch_host_app/organizer/memberships_body.dart';
import 'package:catch_host_app/organizer/memberships_state.dart';
import 'package:catch_host_app/organizer/settings_body.dart';
import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_host_app/organizer/team_body.dart';
import 'package:catch_host_app/organizer/team_state.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  group('Team', () {
    Future<List<String>> pump(
      WidgetTester tester,
      OrganizerTeamState state,
    ) async {
      final hosts = <String>[];
      await pumpOrganizerBody(
        tester,
        OrganizerTeamBody(state: state, onHost: (host) => hosts.add(host.uid)),
      );
      return hosts;
    }

    testWidgets('the owner sees what each host can do and opens one', (
      tester,
    ) async {
      final hosts = await pump(
        tester,
        OrganizerTeamState(
          organizer: lanternLane(),
          currentUid: organizerOwnerUid,
          access: const OrganizerAccess(
            hosts: {
              organizerHostUid: ['door'],
            },
          ),
        ),
      );

      expect(find.text('You'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Runs the door'), findsOneWidget);
      await tester.tap(find.text('Dev Patel'));
      await tester.tap(find.text('Meher'));
      expect(hosts, [organizerHostUid]);
    });

    testWidgets('a host sees who is on the team and who to ask', (
      tester,
    ) async {
      final hosts = await pump(
        tester,
        OrganizerTeamState(
          organizer: lanternLane(),
          currentUid: organizerHostUid,
        ),
      );

      expect(
        find.text('Only Meher can invite people or change what they can do.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Meher'));
      await tester.tap(find.text('Dev Patel'));
      expect(hosts, isEmpty);
    });
  });

  group('Settings', () {
    testWidgets('shows only what is about the person: profile, alerts, their '
        'organizers and the account', (tester) async {
      final actions = <OrganizerSettingsAction>[];
      final messages = <bool>[];
      await pumpOrganizerBody(
        tester,
        OrganizerSettingsBody(
          state: OrganizerSettingsState(
            name: 'Meher',
            hasProfile: true,
            phone: settingsMaskedPhone('+91 90000 00015'),
            organizerNames: const [
              'Lantern Lane Social',
              'Harbour Quiz League',
            ],
            messagesOn: true,
          ),
          onAction: actions.add,
          onMessages: messages.add,
          onUsageSharing: (_) {},
        ),
      );

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Your profile'), lessThan(top('Tell me when')));
      expect(top('Tell me when'), lessThan(top('Organizers')));
      expect(top('Organizers'), lessThan(top('Account')));
      expect(find.text('+91 90000 ·····'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      // Agents and Help are rows on the tab itself.
      expect(find.text('Connected agents'), findsNothing);
      expect(find.text('Help'), findsNothing);
      expect(find.text('Guides'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('settings-notify-messages')));
      await tester.tap(find.text('Name and bio'));
      await tester.tap(find.text('See your profile'));
      await tester.tap(find.text('Switch organizer'));
      await tester.tap(find.text('Delete your account'));
      await tester.tap(find.text('Sign out'));
      expect(messages, [false]);
      expect(actions, [
        OrganizerSettingsAction.editName,
        OrganizerSettingsAction.previewProfile,
        OrganizerSettingsAction.switchOrganizer,
        OrganizerSettingsAction.deleteAccount,
        OrganizerSettingsAction.signOut,
      ]);
    });

    testWidgets('without an organizer, Settings is the way to Help', (
      tester,
    ) async {
      final actions = <OrganizerSettingsAction>[];
      await pumpOrganizerBody(
        tester,
        OrganizerSettingsBody(
          state: const OrganizerSettingsState(name: 'Meher'),
          onAction: actions.add,
          onMessages: (_) {},
          onUsageSharing: (_) {},
        ),
      );
      expect(find.text('Switch organizer'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settings-row-help')));
      expect(actions, [OrganizerSettingsAction.help]);
    });
  });

  group('Memberships', () {
    HostMembershipProgramView program({
      bool enabled = false,
      int members = 12,
      HostMembershipUnavailableReason? unavailableReason,
    }) => HostMembershipProgramView(
      enabled: enabled,
      testMode: false,
      billingPause: HostMembershipBillingPauseState.active,
      memberCount: enabled ? members : 0,
      routeAccountReady: true,
      feeConfigured: true,
      exists: enabled,
      paymentMode: HostMembershipPaymentMode.hostCollected,
      unavailableReason: unavailableReason,
    );

    Future<(List<OrganizerMembershipsAction>, List<HostMembershipPlan>)> pump(
      WidgetTester tester,
      OrganizerMembershipsState state,
    ) async {
      final actions = <OrganizerMembershipsAction>[];
      final plans = <HostMembershipPlan>[];
      await pumpOrganizerBody(
        tester,
        OrganizerMembershipsBody(
          state: state,
          currency: 'INR',
          onAction: actions.add,
          onOpenPlan: plans.add,
        ),
      );
      return (actions, plans);
    }

    testWidgets('an off programme can be turned on', (tester) async {
      final (actions, _) = await pump(
        tester,
        OrganizerMembershipsState(program: program()),
      );

      expect(find.text('Off'), findsOneWidget);
      expect(find.text('Make your first plan'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('host-memberships-enable')));
      await tester.tap(find.text('New plan'));
      expect(actions, [
        OrganizerMembershipsAction.enable,
        OrganizerMembershipsAction.newPlan,
      ]);
    });

    testWidgets('a live programme with no plan asks for the first one, with '
        'nobody to count and nothing to pause', (tester) async {
      final (actions, _) = await pump(
        tester,
        OrganizerMembershipsState(program: program(enabled: true, members: 0)),
      );
      expect(find.text('Make your first plan'), findsOneWidget);
      expect(find.text('Members'), findsNothing);
      expect(
        find.byKey(const ValueKey('host-memberships-billing-pause')),
        findsNothing,
      );
      await tester.tap(find.text('New plan'));
      expect(actions, [OrganizerMembershipsAction.newPlan]);
    });

    testWidgets('without a payment account, it says to connect one', (
      tester,
    ) async {
      await pump(
        tester,
        OrganizerMembershipsState(
          program: program(
            unavailableReason:
                HostMembershipUnavailableReason.accountNotConnected,
          ),
        ),
      );

      expect(
        find.text(
          'Connect a payment account in Payments and billing to sell '
          'memberships. Members pay you directly.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a live programme pauses billing and opens its plans', (
      tester,
    ) async {
      final plan = testPlan();
      final (actions, plans) = await pump(
        tester,
        OrganizerMembershipsState(
          program: program(enabled: true),
          plans: [plan],
        ),
      );

      await tester.tap(
        find.byKey(const ValueKey('host-memberships-billing-pause')),
      );
      await tester.tap(find.byKey(ValueKey('host-membership-plan-${plan.id}')));
      expect(actions, [OrganizerMembershipsAction.pauseBilling]);
      expect(plans, [plan]);
    });

    testWidgets('a command shows on its own row, and its failure stays', (
      tester,
    ) async {
      final on = program(enabled: true);
      await pump(
        tester,
        OrganizerMembershipsState(
          program: on,
          running: OrganizerMembershipsAction.pauseBilling,
        ),
      );
      expect(
        tester
            .widget<CatchLinkRow>(
              find.byKey(const ValueKey('host-memberships-billing-pause')),
            )
            .busy,
        isTrue,
      );
      await pump(
        tester,
        OrganizerMembershipsState(
          program: on,
          failure: (
            action: OrganizerMembershipsAction.pauseBilling,
            error: StateError('offline'),
          ),
        ),
      );
      expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    });

    testWidgets('a failed read offers a retry', (tester) async {
      final (actions, _) = await pump(
        tester,
        OrganizerMembershipsState(error: StateError('offline')),
      );

      await tester.tap(find.text('Try again'));
      expect(actions, [OrganizerMembershipsAction.retry]);
    });
  });
}
