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

/// Memberships as plain values: the programme, its plans, and whether a
/// command is running.
@immutable
class OrganizerMembershipsState {
  const OrganizerMembershipsState({
    this.program,
    this.plans = const <HostMembershipPlan>[],
    this.pending = false,
    this.error,
    this.failure,
  });

  /// Null while the programme is first read.
  final HostMembershipProgramView? program;
  final List<HostMembershipPlan> plans;

  final bool pending;

  /// The programme could not be read.
  final Object? error;

  /// Why the last command did not go through.
  final Object? failure;

  List<HostMembershipPlan> get activePlans => [
    for (final plan in plans)
      if (plan.status != HostMembershipPlanStatus.archived) plan,
  ];
}
