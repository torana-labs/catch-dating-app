import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'my_memberships_controller.g.dart';

/// One membership change: which membership, and pause, resume or cancel.
typedef MembershipChange = ({String membershipId, HostMembershipAction action});

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the changes asked for and not done yet, one after the other,
/// so only their buttons spin.
@riverpod
class MyMembershipsController extends _$MyMembershipsController {
  /// Keyed by the membership, so what failed for one stays with it.
  static final changeMutation = Mutation<void>();

  final _writes = WritesInTurn<void>();

  @override
  List<MembershipChange> build() => const [];

  Future<void> change({
    required String membershipId,
    required HostMembershipAction action,
  }) async {
    final change = (membershipId: membershipId, action: action);
    state = [...state, change];
    try {
      await _writes.run(
        () => ref
            .read(hostMembershipRepositoryProvider)
            .manageMembership(membershipId: membershipId, action: action),
        action: change,
      );
    } finally {
      if (ref.mounted) state = [...state]..remove(change);
    }
  }
}
