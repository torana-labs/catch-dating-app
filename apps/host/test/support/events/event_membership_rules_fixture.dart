import 'package:catch_host_app/create/host_event_membership_rules_controller.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Answers the edit form's paid-membership read for an organizer without paid
/// memberships, so the form has no section for them.
Override eventWithoutMembershipRules(String eventId) =>
    hostEventMembershipRulesControllerProvider(eventId).overrideWithBuild(
      (ref, _) => HostEventMembershipRules(
        eventId: eventId,
        overrides: const [],
        earlyAccessHours: null,
        generalSaleOpensAt: null,
        membersOnly: false,
        revision: 0,
        plans: const [],
      ),
    );
