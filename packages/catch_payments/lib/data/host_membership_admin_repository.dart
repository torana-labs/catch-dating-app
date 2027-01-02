import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_fields.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_membership_admin_repository.g.dart';

enum HostMembershipProgramCommand {
  get,
  enable,
  disable,
  pauseBilling,
  resumeBilling,
}

/// Organizer-manager membership administration. All reads and writes go
/// through manager-authorized callables.
class HostMembershipAdminRepository {
  const HostMembershipAdminRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<HostMembershipProgramView> program({
    required String organizerId,
    HostMembershipProgramCommand command = HostMembershipProgramCommand.get,
  }) => _functions.callServer(
    'manageHostMembershipProgram',
    payload: {'action': command.name, 'organizerId': organizerId},
    action: 'manage membership program',
    parse: HostMembershipProgramView.fromResponse,
  );

  Future<List<HostMembershipPlan>> listPlans(String organizerId) =>
      _plans({'action': 'list', 'organizerId': organizerId});

  Future<List<HostMembershipPlan>> savePlan({
    required String organizerId,
    required HostMembershipPlanDraft draft,
    String? planId,
    int? expectedRevision,
  }) => _plans({
    'action': 'save',
    'organizerId': organizerId,
    'planId': planId,
    'expectedRevision': expectedRevision,
    'plan': draft.toPayload(),
  });

  Future<List<HostMembershipPlan>> publishPlan({
    required String organizerId,
    required String planId,
  }) => _plans({
    'action': 'publish',
    'organizerId': organizerId,
    'planId': planId,
  });

  Future<List<HostMembershipPlan>> archivePlan({
    required String organizerId,
    required String planId,
  }) => _plans({
    'action': 'archive',
    'organizerId': organizerId,
    'planId': planId,
  });

  Future<HostEventMembershipRules> eventRules(String eventId) =>
      _functions.callServer(
        'manageEventMembershipRules',
        payload: {'action': 'get', 'eventId': eventId},
        action: 'read event membership rules',
        parse: HostEventMembershipRules.fromResponse,
      );

  Future<HostEventMembershipRules> saveEventRules({
    required String eventId,
    required List<HostEventMemberPriceOverride> overrides,
    required int? earlyAccessHours,
    required bool membersOnly,
    required int? expectedRevision,
  }) => _functions.callServer(
    'manageEventMembershipRules',
    payload: {
      'action': 'save',
      'eventId': eventId,
      'memberPriceOverrides': [
        for (final entry in overrides) entry.toPayload(),
      ],
      'earlyAccessHours': earlyAccessHours,
      'membersOnly': membersOnly,
      'expectedRevision': expectedRevision,
    },
    action: 'save event membership rules',
    parse: HostEventMembershipRules.fromResponse,
  );

  Future<HostEventMembershipRules> clearEventRules(String eventId) =>
      _functions.callServer(
        'manageEventMembershipRules',
        payload: {'action': 'clear', 'eventId': eventId},
        action: 'clear event membership rules',
        parse: HostEventMembershipRules.fromResponse,
      );

  Future<List<HostMembershipPlan>> _plans(Map<String, Object?> payload) =>
      _functions.callServer(
        'manageHostMembershipPlans',
        payload: payload,
        action: 'manage membership plans',
        parse: (data) {
          final plans = membershipMap(data, 'membership plans')['plans'];
          if (plans is! List<Object?>) {
            throw const FormatException('Invalid membership plans.');
          }
          return List<HostMembershipPlan>.unmodifiable(
            plans.map((item) {
              final plan = membershipMap(item, 'plan');
              return HostMembershipPlan.fromMap(
                membershipString(plan, 'planId'),
                plan,
              );
            }),
          );
        },
      );
}

@riverpod
HostMembershipAdminRepository hostMembershipAdminRepository(Ref ref) =>
    HostMembershipAdminRepository(ref.watch(firebaseFunctionsProvider));
