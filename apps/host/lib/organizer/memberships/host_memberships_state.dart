import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';

/// Provider-free Host memberships settings state.
class HostMembershipsState {
  const HostMembershipsState({required this.program, required this.plans});

  final HostMembershipProgramView program;
  final List<HostMembershipPlan> plans;

  HostMembershipsState withProgram(HostMembershipProgramView program) =>
      HostMembershipsState(program: program, plans: plans);

  HostMembershipsState withPlans(List<HostMembershipPlan> plans) =>
      HostMembershipsState(program: program, plans: plans);
}
