import 'dart:async';

import 'package:catch_consumer_app/memberships/my_memberships_controller.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Memberships extends Fake implements HostMembershipRepository {
  final sent = <String>[];
  final answers = <Completer<void>>[];

  @override
  Future<void> manageMembership({
    required String membershipId,
    required HostMembershipAction action,
  }) {
    sent.add('${action.name} $membershipId');
    answers.add(Completer<void>());
    return answers.last.future;
  }
}

void main() {
  test('two memberships changed in a row are both sent, each with its own '
      'failure', () async {
    final memberships = _Memberships();
    final container = ProviderContainer(
      overrides: [
        hostMembershipRepositoryProvider.overrideWithValue(memberships),
      ],
    );
    addTearDown(container.dispose);
    container.listen(myMembershipsControllerProvider, (_, _) {});
    Future<void> change(String id, HostMembershipAction action) {
      final mutation = MyMembershipsController.changeMutation(id);
      container.listen(mutation, (_, _) {});
      return mutation
          .run(
            container,
            (tx) => tx
                .get(myMembershipsControllerProvider.notifier)
                .change(membershipId: id, action: action),
          )
          .then((_) {}, onError: (Object _) {});
    }

    final first = change('runners', HostMembershipAction.pause);
    final second = change('quiz', HostMembershipAction.resume);
    await flushTestEventQueue();
    expect(memberships.sent, ['pause runners']);
    expect(container.read(myMembershipsControllerProvider), hasLength(2));

    memberships.answers.first.completeError(StateError('refused'));
    await first;
    await flushTestEventQueue();
    expect(memberships.sent, ['pause runners', 'resume quiz']);
    memberships.answers.last.complete();
    await second;
    expect(container.read(myMembershipsControllerProvider), isEmpty);
    bool failed(String id) =>
        container.read(MyMembershipsController.changeMutation(id)).hasError;
    expect(failed('runners'), isTrue);
    expect(failed('quiz'), isFalse);
  });
}
