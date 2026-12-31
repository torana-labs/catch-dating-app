import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:flutter/foundation.dart';

/// Someone about to be answered, by the pile they are in.
typedef HostAnswerPerson = ({String name, HostApplicationPile pile});

/// How far sending the piles has come. It outlives the sheet it was sent
/// from, so nobody is left half answered when the sheet closes.
@immutable
class HostApplicationAnswerState {
  const HostApplicationAnswerState({
    this.people = const <String, HostAnswerPerson>{},
    this.outcomes = const <String, HostApplicationAnswerOutcome>{},
    this.sending = false,
  });

  /// Everyone being answered, by application.
  final Map<String, HostAnswerPerson> people;

  /// Those the server has answered for.
  final Map<String, HostApplicationAnswerOutcome> outcomes;
  final bool sending;

  /// Something was sent and its result has not been put away.
  bool get started => people.isNotEmpty;

  int sentTo(HostApplicationPile pile) => people.entries
      .where(
        (person) =>
            person.value.pile == pile &&
            outcomes[person.key] == HostApplicationAnswerOutcome.sent,
      )
      .length;

  /// Who was not answered, and why.
  Map<HostAnswerPerson, HostApplicationAnswerOutcome> get left => {
    for (final MapEntry(:key, :value) in outcomes.entries)
      if (value != HostApplicationAnswerOutcome.sent) people[key]!: value,
  };

  /// Those worth sending again as they are.
  Map<String, HostAnswerPerson> get failed => {
    for (final MapEntry(:key, :value) in people.entries)
      if (outcomes[key] == HostApplicationAnswerOutcome.failed) key: value,
  };
}
