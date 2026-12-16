/// Paid host memberships: plans, member records, checkout and badges.
///
/// Cross-feature consumers (event checkout, organizer page, profile, Host
/// rosters) import this barrel instead of presentation internals.
library;

export 'package:catch_dating_app/contexts/payments/data/host_membership_repository.dart';
export 'package:catch_dating_app/contexts/payments/domain/host_membership.dart';
export 'package:catch_dating_app/contexts/payments/domain/host_membership_benefit_use.dart';
export 'package:catch_dating_app/contexts/payments/domain/host_membership_event_facts.dart';
export 'package:catch_dating_app/contexts/payments/domain/host_membership_plan.dart';
