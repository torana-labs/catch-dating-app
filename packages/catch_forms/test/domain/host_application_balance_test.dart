import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _read({Object? balance, Object? event}) => {
  'organizerId': 'org-1',
  'formId': 'form-1',
  'questions': [
    {
      'questionId': 'side',
      'label': 'I am joining as',
      'options': [
        {'value': 'women', 'label': 'A woman'},
        {'value': 'men', 'label': 'A man'},
      ],
    },
  ],
  'balance': balance,
  'people': [
    {'applicationId': 'app-1', 'alreadyIn': true, 'answer': 'women'},
    {
      'applicationId': 'app-2',
      'alreadyIn': false,
      'pile': 'maybe',
      'answer': null,
    },
  ],
  'morePeople': false,
  'event': event,
};

void main() {
  test('reads who is counted, by what, and the event they are for', () {
    const chosen = HostApplicationBalance(
      questionId: 'side',
      goals: {'women': 12},
    );
    final read = HostApplicationBalanceRead.fromCallableData(
      _read(
        balance: chosen.toJson(),
        event: {'eventId': 'event-1', 'capacity': 24, 'booked': 6},
      ),
    );
    expect(read.question!.options, {'women': 'A woman', 'men': 'A man'});
    expect(read.balance!.goals, {'women': 12});
    expect(read.people, {
      'app-1': (alreadyIn: true, pile: null, answer: 'women'),
      'app-2': (
        alreadyIn: false,
        pile: HostApplicationPile.maybe,
        answer: null,
      ),
    });
    expect(read.event, (capacity: 24, booked: 6));
  });

  test('counts by nothing until a question is chosen', () {
    final read = HostApplicationBalanceRead.fromCallableData(_read());
    expect(read.question, isNull);
    expect(read.event, isNull);
  });
}
