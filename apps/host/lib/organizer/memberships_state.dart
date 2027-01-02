import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:flutter/foundation.dart';

/// What a control on Memberships asks for.
enum OrganizerMembershipsAction {
  enable,
  pauseBilling,
  resumeBilling,
  newPlan,
  setUpPayouts,
  retry,
}

/// Memberships as plain values: the programme, its plans, and how its last
/// command went.
@immutable
class OrganizerMembershipsState {
  const OrganizerMembershipsState({
    this.program,
    this.plans = const <HostMembershipPlan>[],
    this.running,
    this.failure,
    this.error,
  });

  /// Null while the programme is first read.
  final HostMembershipProgramView? program;
  final List<HostMembershipPlan> plans;

  /// The command on its way; the others wait until it is done.
  final OrganizerMembershipsAction? running;

  /// What the last command failed with, and which one it was.
  final ({OrganizerMembershipsAction action, Object error})? failure;

  /// The programme could not be read.
  final Object? error;

  List<HostMembershipPlan> get activePlans => [
    for (final plan in plans)
      if (plan.status != HostMembershipPlanStatus.archived) plan,
  ];
}
