import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_team_management_controller.g.dart';

@riverpod
class HostTeamManagementController extends _$HostTeamManagementController {
  static final addHostMutation = Mutation<void>();
  static final setHostPermissionsMutation = Mutation<void>();
  static final removeHostMutation = Mutation<void>();
  static final transferOwnershipMutation = Mutation<void>();
  static final closeOrganizerMutation = Mutation<void>();

  @override
  void build() {}

  Future<void> addHostByPhone({
    required String organizerId,
    required String phoneNumber,
    required Set<OrganizerPermission> permissions,
  }) async {
    requireSignedInUid(ref, action: 'add an organizer manager');
    await ref
        .read(organizersRepositoryProvider)
        .addOrganizerHost(
          organizerId: organizerId,
          phoneNumber: phoneNumber,
          permissions: permissions,
        );
  }

  /// Saves what one host can do and the limit on their agents; both replace
  /// what was there. A null [agentPermissions] sets no limit.
  Future<void> setHostPermissions({
    required String organizerId,
    required String uid,
    required Set<OrganizerPermission> permissions,
    required Set<OrganizerPermission>? agentPermissions,
  }) async {
    requireSignedInUid(ref, action: 'change what a host can do');
    await ref
        .read(organizersRepositoryProvider)
        .setOrganizerHostPermissions(
          organizerId: organizerId,
          uid: uid,
          permissions: permissions,
          agentPermissions: agentPermissions,
        );
  }

  Future<void> removeHost({
    required String organizerId,
    required String uid,
  }) async {
    requireSignedInUid(ref, action: 'remove an organizer manager');
    await ref
        .read(organizersRepositoryProvider)
        .removeOrganizerHost(organizerId: organizerId, uid: uid);
  }

  Future<void> closeOrganizer(String organizerId) async {
    requireSignedInUid(ref, action: 'close an organizer');
    await ref
        .read(organizersRepositoryProvider)
        .closeOrganizer(organizerId: organizerId);
  }

  Future<void> transferOwnership({
    required String organizerId,
    required String uid,
  }) async {
    requireSignedInUid(ref, action: 'transfer organizer ownership');
    await ref
        .read(organizersRepositoryProvider)
        .transferOrganizerOwnership(organizerId: organizerId, uid: uid);
  }
}
