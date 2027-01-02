import 'dart:async';

import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_payments/data/host_membership_admin_repository.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A change of the programme made while another is on its way goes after it,
/// and the same one goes only once.
void main() {
  test(
    'pause tapped twice and then resume sends one pause, then resume',
    () async {
      final repository = _Repository();
      final container = ProviderContainer(
        overrides: [
          hostMembershipAdminRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final provider = hostMembershipsControllerProvider('org_test');
      container.listen(provider, (_, _) {});
      await container.read(provider.future);

      final controller = container.read(provider.notifier);
      final held = repository.held = Completer<void>();
      final sent = [
        controller.runProgram(HostMembershipProgramCommand.pauseBilling),
        controller.runProgram(HostMembershipProgramCommand.pauseBilling),
        controller.runProgram(HostMembershipProgramCommand.resumeBilling),
      ];
      await pumpEventQueue();
      expect(repository.sent, [HostMembershipProgramCommand.pauseBilling]);

      held.complete();
      await Future.wait(sent);
      expect(repository.sent, [
        HostMembershipProgramCommand.pauseBilling,
        HostMembershipProgramCommand.resumeBilling,
      ]);
      expect(
        container.read(provider).requireValue.program.billingPause,
        HostMembershipBillingPauseState.active,
      );
    },
  );
}

class _Repository extends Fake implements HostMembershipAdminRepository {
  final sent = <HostMembershipProgramCommand>[];
  Completer<void>? held;

  @override
  Future<HostMembershipProgramView> program({
    required String organizerId,
    HostMembershipProgramCommand? command,
  }) async {
    if (command != null) sent.add(command);
    await held?.future;
    return HostMembershipProgramView(
      enabled: true,
      testMode: false,
      billingPause: command == HostMembershipProgramCommand.pauseBilling
          ? HostMembershipBillingPauseState.paused
          : HostMembershipBillingPauseState.active,
      memberCount: 3,
      routeAccountReady: true,
      feeConfigured: true,
      exists: true,
    );
  }

  @override
  Future<List<HostMembershipPlan>> listPlans(String organizerId) async =>
      const [];
}
