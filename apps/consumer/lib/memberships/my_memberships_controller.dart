import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'my_memberships_controller.g.dart';

/// One membership change: which membership, and pause, resume or cancel.
typedef MembershipChange = ({String membershipId, HostMembershipAction action});

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the change on its way, so only that button spins while the
/// rest wait; null at rest.
@riverpod
class MyMembershipsController extends _$MyMembershipsController {
  static final changeMutation = Mutation<void>();

  @override
  MembershipChange? build() => null;

  Future<void> change({
    required String membershipId,
    required HostMembershipAction action,
  }) async {
    state = (membershipId: membershipId, action: action);
    try {
      await ref
          .read(hostMembershipRepositoryProvider)
          .manageMembership(membershipId: membershipId, action: action);
    } finally {
      if (ref.mounted) state = null;
    }
  }
}
