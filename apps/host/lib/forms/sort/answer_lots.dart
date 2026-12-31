import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';

/// Answers [people] a lot of [limit] at a time, those who are in first, and
/// shows how far it has come after each lot. One lot that does not go
/// through leaves the rest to be sent again.
Future<void> sendHostAnswers(
  Map<String, HostAnswerPerson> people, {
  required int limit,
  required Future<Map<String, HostApplicationAnswerOutcome>> Function(
    Map<String, HostApplicationPile> lot,
  )
  send,
  required void Function(HostApplicationAnswerState state) show,
}) async {
  final order = [
    for (final pile in const [
      HostApplicationPile.letIn,
      HostApplicationPile.notNow,
    ])
      for (final MapEntry(:key, :value) in people.entries)
        if (value.pile == pile) key,
  ];
  final outcomes = <String, HostApplicationAnswerOutcome>{};
  void showAs({required bool sending}) => show(
    HostApplicationAnswerState(
      people: Map.unmodifiable(people),
      outcomes: Map.unmodifiable(outcomes),
      sending: sending,
    ),
  );
  showAs(sending: true);
  var offline = false;
  for (var start = 0; start < order.length; start += limit) {
    final lot = order.skip(start).take(limit);
    try {
      if (offline) throw StateError('An earlier lot did not go through.');
      outcomes.addAll(await send({for (final id in lot) id: people[id]!.pile}));
    } on Object {
      // Shown beside each of them, with a way to send them again. The
      // server answers nobody twice, so a lost reply is safe to repeat.
      offline = true;
      for (final id in lot) {
        outcomes[id] = HostApplicationAnswerOutcome.failed;
      }
    }
    showAs(sending: true);
  }
  showAs(sending: false);
}
