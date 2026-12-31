import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

const _letIn = HostApplicationPile.letIn;
const _maybe = HostApplicationPile.maybe;

const HostBalanceQuestion _side = (
  questionId: 'side',
  label: 'I am joining as',
  options: {'women': 'Women', 'men': 'Men'},
);

HostApplicationBalanceRead _read(
  Map<String, HostBalancePerson> people, {
  HostBalanceQuestion question = _side,
  Map<String, int> goals = const {},
}) => HostApplicationBalanceRead(
  questions: [question],
  balance: HostApplicationBalance(questionId: 'side', goals: goals),
  people: people,
);

void main() {
  test('counts who is in, in the In pile and in Maybe, by answer', () {
    final tally = HostApplicationTally.of(
      _read(
        {
          '1': (alreadyIn: true, pile: null, answer: 'women'),
          '2': (alreadyIn: false, pile: _letIn, answer: 'women'),
          '3': (alreadyIn: false, pile: _maybe, answer: 'men'),
          '4': (
            alreadyIn: false,
            pile: HostApplicationPile.notNow,
            answer: 'men',
          ),
          '5': (alreadyIn: false, pile: null, answer: 'men'),
          '6': (alreadyIn: false, pile: _letIn, answer: null),
        },
        goals: {'women': 12},
      ),
      const HostApplicationSortState(),
    );
    expect(tally.everyone.coming, 3);
    expect(tally.everyone.most, 4);
    expect(tally.noAnswer, 1);
    final [women, men] = tally.groups;
    expect((women.label, women.count.coming, women.goal), ('Women', 2, 12));
    expect((men.label, men.count.coming, men.count.maybe), ('Men', 0, 1));
    expect(tally.widest, 2);
  });

  test('goes by the piles on show, before the server has a move', () {
    final read = _read({
      'application-ada': (alreadyIn: false, pile: _maybe, answer: 'women'),
      'application-ben': (alreadyIn: false, pile: _letIn, answer: 'men'),
    });
    final tally = HostApplicationTally.of(
      read,
      HostApplicationSortState(
        entries: [
          formEntry(id: 'ada', name: 'Ada Lane', pile: _maybe),
          formEntry(id: 'ben', name: 'Ben Shaw'),
        ],
        moves: const {'application-ada': _letIn},
      ),
    );
    expect(tally.everyone.letIn, 1);
    expect(tally.groups.map((group) => group.count.coming), [1, 0]);
  });

  test('typed answers count together, and unused ones leave a long list', () {
    final tally = HostApplicationTally.of(
      _read(
        {
          '1': (alreadyIn: true, pile: null, answer: 'Triathlete'),
          '2': (alreadyIn: true, pile: null, answer: 'e'),
        },
        question: (
          questionId: 'side',
          label: 'What do you run?',
          options: {for (final value in 'abcde'.split('')) value: value},
        ),
        goals: {'b': 4},
      ),
      const HostApplicationSortState(),
    );
    expect(tally.groups.map((group) => group.label), ['b', 'e', null]);
  });
}
