import 'package:catch_forms/domain/forms/form_operation_fields.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:meta/meta.dart';

/// What a team counts applicants by while they sort them: one question of
/// their own form, and how many people they want for some of its answers.
@immutable
class HostApplicationBalance {
  const HostApplicationBalance({
    required this.questionId,
    this.goals = const <String, int>{},
  });

  static HostApplicationBalance? fromNullable(Object? data) {
    if (data == null) return null;
    final map = formOperationRequiredMap(data, 'application balance');
    return HostApplicationBalance(
      questionId: formOperationRequiredString(map, 'questionId'),
      goals: {
        for (final goal in formOperationMapList(map['goals'], 'balance goals'))
          formOperationRequiredString(goal, 'value'): formOperationRequiredInt(
            goal,
            'people',
          ),
      },
    );
  }

  final String questionId;

  /// People wanted, by answer. An answer that is not here has no goal.
  final Map<String, int> goals;

  Map<String, Object?> toJson() => {
    'questionId': questionId,
    'goals': [
      for (final MapEntry(:key, :value) in goals.entries)
        {'value': key, 'people': value},
    ],
  };
}

/// A question the form asks with one answer each, so it can be counted by.
typedef HostBalanceQuestion = ({
  String questionId,
  String label,

  /// Each answer's label, by its value, in the form's order.
  Map<String, String> options,
});

/// Someone waiting or already in, with their answer to the question counted.
typedef HostBalancePerson = ({
  bool alreadyIn,
  HostApplicationPile? pile,
  String? answer,
});

/// How many places the form's event has, and how many are booked.
typedef HostBalanceEvent = ({int capacity, int booked});

/// Everyone one form's count covers, as the server reads them when asked.
@immutable
class HostApplicationBalanceRead {
  const HostApplicationBalanceRead({
    this.questions = const <HostBalanceQuestion>[],
    this.balance,
    this.people = const <String, HostBalancePerson>{},
    this.morePeople = false,
    this.event,
  });

  factory HostApplicationBalanceRead.fromCallableData(Object? data) {
    final map = formOperationRequiredMap(data, 'application balance');
    final event = map['event'];
    return HostApplicationBalanceRead(
      questions: [
        for (final question in formOperationMapList(
          map['questions'],
          'balance questions',
        ))
          (
            questionId: formOperationRequiredString(question, 'questionId'),
            label: formOperationRequiredString(question, 'label'),
            options: {
              for (final option in formOperationMapList(
                question['options'],
                'balance answers',
              ))
                formOperationRequiredString(option, 'value'):
                    formOperationRequiredString(option, 'label'),
            },
          ),
      ],
      balance: HostApplicationBalance.fromNullable(map['balance']),
      people: {
        for (final person in formOperationMapList(
          map['people'],
          'balance people',
        ))
          formOperationRequiredString(person, 'applicationId'): (
            alreadyIn: formOperationRequiredBool(person, 'alreadyIn'),
            pile: HostApplicationPile.fromNullable(person['pile']),
            answer: formOperationNullableString(person['answer']),
          ),
      },
      morePeople: formOperationRequiredBool(map, 'morePeople'),
      event: event == null
          ? null
          : _event(formOperationRequiredMap(event, 'balance event')),
    );
  }

  static HostBalanceEvent _event(Map<Object?, Object?> map) => (
    capacity: formOperationRequiredInt(map, 'capacity'),
    booked: formOperationRequiredInt(map, 'booked'),
  );

  final List<HostBalanceQuestion> questions;

  /// Null until the team chooses a question the form still asks.
  final HostApplicationBalance? balance;

  /// By application.
  final Map<String, HostBalancePerson> people;

  /// The form has more people than were counted.
  final bool morePeople;

  /// Null when the form is not for one event.
  final HostBalanceEvent? event;

  /// The question [balance] counts by.
  HostBalanceQuestion? get question => questions
      .where((question) => question.questionId == balance?.questionId)
      .firstOrNull;
}
