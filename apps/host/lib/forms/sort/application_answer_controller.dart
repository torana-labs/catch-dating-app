import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'application_answer_controller.g.dart';

/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.
@riverpod
class HostApplicationAnswerController
    extends _$HostApplicationAnswerController {
  @override
  HostApplicationAnswerState build({
    required String organizerId,
    required String formId,
  }) => const HostApplicationAnswerState();

  Future<void> send(Map<String, HostAnswerPerson> people) async {
    if (state.sending || people.isEmpty) return;
    final open = ref.keepAlive();
    final repository = ref.read(hostApplicationRepositoryProvider);
    final order = [
      for (final pile in const [
        HostApplicationPile.letIn,
        HostApplicationPile.notNow,
      ])
        for (final MapEntry(:key, :value) in people.entries)
          if (value.pile == pile) key,
    ];
    final outcomes = <String, HostApplicationAnswerOutcome>{};
    void show({required bool sending}) => state = HostApplicationAnswerState(
      people: Map.unmodifiable(people),
      outcomes: Map.unmodifiable(outcomes),
      sending: sending,
    );
    show(sending: true);
    const limit = HostApplicationRepository.answerLimit;
    var offline = false;
    for (var start = 0; start < order.length; start += limit) {
      final lot = order.skip(start).take(limit);
      try {
        if (offline) throw StateError('An earlier lot did not go through.');
        outcomes.addAll(
          await repository.answerApplications(
            organizerId: organizerId,
            piles: {for (final id in lot) id: people[id]!.pile},
          ),
        );
      } on Object {
        // Shown beside each of them, with a way to send them again. The
        // server answers nobody twice, so a lost reply is safe to repeat.
        offline = true;
        for (final id in lot) {
          outcomes[id] = HostApplicationAnswerOutcome.failed;
        }
      }
      show(sending: true);
    }
    show(sending: false);
    open.close();
  }

  /// Puts the result away.
  void clear() {
    if (!state.sending) state = const HostApplicationAnswerState();
  }
}
