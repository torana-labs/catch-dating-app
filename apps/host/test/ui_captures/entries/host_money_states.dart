// Getting paid and Memberships while something is missing, saving or failed:
// the payment key an organizer in Nepal pastes, and a membership plan that is
// still a draft. Each capture draws the route's own screen.

import 'dart:async';

import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/memberships/host_membership_plan_screen.dart';
import 'package:catch_host_app/organizer/memberships_screen.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_host_app/organizer/payments_screen.dart';
import 'package:catch_payments/data/host_membership_admin_repository.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

final _nepal = organizerCaptureOrganizer.copyWith(location: 'kathmandu');

const _live = OrganizerKeyConnection(
  connectionId: 'capture-key',
  status: OrganizerKeyConnectionStatus.ready,
  mode: OrganizerKeyConnectionMode.live,
);

const _broken = OrganizerKeyConnection(
  connectionId: 'capture-key',
  status: OrganizerKeyConnectionStatus.needsAttention,
  mode: OrganizerKeyConnectionMode.test,
  lastErrorCode: 'keyRejected',
);

/// Getting paid for an organizer in Nepal, whose key stands as [state] says.
List<Object> _key(HostKeyConnectionState state) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_nepal],
    ownedOrganizers: [_nepal],
  ),
  hostKeyConnectionControllerProvider.overrideWith2((_) => _Key(state)),
  hostEventDefaultsControllerProvider(_nepal.id).overrideWithValue(
    const HostEventDefaultsState(
      status: HostEventDefaultsStatus.ready,
      preferences: ManagerEventSetupPreferences(),
    ),
  ),
];

class _Key extends HostKeyConnectionController {
  _Key(this._state);

  final HostKeyConnectionState _state;

  @override
  Future<HostKeyConnectionState> build(
    String organizerId,
    OrganizerKeyPaymentProvider provider,
  ) async => _state;
}

Widget _payments(BuildContext context) =>
    OrganizerPaymentsScreen(organizerId: _nepal.id);

final _draft = HostMembershipPlan(
  id: 'plan-regulars',
  organizerId: organizerCaptureOrganizer.id,
  name: 'Regulars',
  description: 'For people who come most weeks.',
  status: HostMembershipPlanStatus.draft,
  monthlyPriceInPaise: 150000,
  annualPriceInPaise: null,
  memberCap: null,
  activeMemberCount: 0,
  trialDays: 0,
  benefits: const [HostMembershipEventDiscount(20)],
  perks: const ['A coffee on the house after each run'],
  maxUpcomingMemberPricedBookings: null,
  sortOrder: 0,
  revision: 1,
);

/// The organizer's memberships, where every command ends as [command] does.
List<Object> _memberships(Future<Never> Function() command) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
  ),
  hostMembershipAdminRepositoryProvider.overrideWithValue(_Plans(command)),
];

Future<Never> _fails() async => throw StateError('offline');
Future<Never> _neverAnswers() => Completer<Never>().future;

class _Plans extends Fake implements HostMembershipAdminRepository {
  _Plans(this._command);

  final Future<Never> Function() _command;

  @override
  Future<HostMembershipProgramView> program({
    required String organizerId,
    HostMembershipProgramCommand command = HostMembershipProgramCommand.get,
  }) async => command == HostMembershipProgramCommand.get
      ? const HostMembershipProgramView(
          enabled: true,
          testMode: false,
          billingPause: HostMembershipBillingPauseState.active,
          memberCount: 46,
          routeAccountReady: true,
          feeConfigured: true,
          exists: true,
          paymentMode: HostMembershipPaymentMode.hostCollected,
        )
      : await _command();

  @override
  Future<List<HostMembershipPlan>> listPlans(String organizerId) async => [
    _draft,
  ];

  @override
  Future<List<HostMembershipPlan>> savePlan({
    required String organizerId,
    required HostMembershipPlanDraft draft,
    String? planId,
    int? expectedRevision,
  }) => _command();

  @override
  Future<List<HostMembershipPlan>> publishPlan({
    required String organizerId,
    required String planId,
  }) => _command();
}

Widget _draftPlan(BuildContext context) => HostMembershipPlanScreen(
  organizerId: organizerCaptureOrganizer.id,
  currencyCode: 'INR',
  plan: _draft,
);

Future<void> _press(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await pumpFeatureUi(tester);
  await tester.tap(control);
  // A spinner never settles.
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump();
  }
}

final hostMoneyStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_payments_key',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _key(const HostKeyConnectionState(connections: [])),
    builder: _payments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_payments_key_live',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _key(const HostKeyConnectionState(connections: [_live])),
    builder: _payments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_payments_key_checking',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _key(
      const HostKeyConnectionState(
        connections: [_live],
        running: HostKeyConnectionCommand.check,
      ),
    ),
    builder: _payments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_payments_key_error',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _key(
      const HostKeyConnectionState(
        connections: [_broken],
        error: OrganizerKeyRejectedException(
          OrganizerKeyPaymentProvider.khalti,
        ),
      ),
    ),
    builder: _payments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_membership_plan_draft',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_fails),
    builder: _draftPlan,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_membership_plan_publishing',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_neverAnswers),
    drive: (tester) => _press(tester, find.text('Put on sale')),
    builder: _draftPlan,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_membership_plan_publish_error',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_fails),
    drive: (tester) => _press(tester, find.text('Put on sale')),
    builder: _draftPlan,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_membership_plan_save_error',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_fails),
    drive: (tester) => _press(tester, find.text('Save plan')),
    builder: _draftPlan,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_memberships_pause_error',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_fails),
    drive: (tester) => _press(tester, find.text('Pause billing for everyone')),
    builder: (context) =>
        OrganizerMembershipsScreen(organizerId: organizerCaptureOrganizer.id),
  ),
];
