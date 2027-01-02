import 'dart:async';

import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../planner_test_pump.dart';

const _answers = [
  HostProgramAnswer(
    functionId: 'sangeet',
    name: 'Sangeet',
    reply: HostProgramReply.noReply,
  ),
  HostProgramAnswer(
    functionId: 'haldi',
    name: 'Haldi',
    reply: HostProgramReply.notInvited,
  ),
];

void main() {
  testWidgets('a changed answer is recorded and shown', (tester) async {
    final recorded = <(String, HostProgramReply)>[];
    await pumpPlannerBody(
      tester,
      HostProgramAnswersSheet(
        guestName: 'Kamla Mehra',
        household: 'The Mehra family',
        answers: _answers,
        onAnswer: (functionId, reply) async {
          recorded.add((functionId, reply));
          return null;
        },
      ),
    );
    expect(find.text('Kamla Mehra'), findsOneWidget);
    expect(find.text('Sangeet'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-answer-sangeet-coming')),
    );
    await tester.pump();
    // An uninvited function takes an answer too.
    await tester.tap(
      find.byKey(const ValueKey('host-programme-answer-haldi-declined')),
    );
    await tester.pump();
    expect(recorded, [
      ('sangeet', HostProgramReply.coming),
      ('haldi', HostProgramReply.declined),
    ]);
  });

  testWidgets('answers picked while one is saved are all recorded, and the '
      'last one for a function goes out last', (tester) async {
    final recorded = <(String, HostProgramReply)>[];
    final saves = <Completer<String?>>[];
    await pumpPlannerBody(
      tester,
      HostProgramAnswersSheet(
        guestName: 'Kamla Mehra',
        answers: _answers,
        onAnswer: (functionId, reply) {
          recorded.add((functionId, reply));
          saves.add(Completer<String?>());
          return saves.last.future;
        },
      ),
    );
    Future<void> pick(String answer) async {
      await tester.tap(find.byKey(ValueKey('host-programme-answer-$answer')));
      await tester.pump();
    }

    await pick('sangeet-coming');
    await pick('haldi-declined');
    await pick('sangeet-maybe');
    expect(recorded, [
      ('sangeet', HostProgramReply.coming),
      ('haldi', HostProgramReply.declined),
    ]);

    saves[0].complete(null);
    await tester.pump();
    expect(recorded.last, ('sangeet', HostProgramReply.maybe));
    saves[1].complete(null);
    saves[2].complete(null);
    await tester.pump();

    // Both are kept: picking them again writes nothing.
    await pick('sangeet-maybe');
    await pick('haldi-declined');
    expect(recorded, hasLength(3));
  });

  testWidgets('a failed write keeps the old answer', (tester) async {
    var calls = 0;
    var succeed = false;
    await pumpPlannerBody(
      tester,
      HostProgramAnswersSheet(
        guestName: 'Kamla Mehra',
        answers: _answers,
        onAnswer: (_, _) async {
          calls++;
          return succeed ? null : 'That wasn’t saved.';
        },
      ),
    );
    final maybe = find.byKey(
      const ValueKey('host-programme-answer-sangeet-maybe'),
    );
    await tester.tap(maybe);
    await tester.pump();
    expect(find.text('That wasn’t saved.'), findsOneWidget);
    // The failed answer was not kept, so choosing it again writes again;
    // once it is saved, choosing it again does nothing.
    succeed = true;
    await tester.tap(maybe);
    await tester.pump();
    await tester.tap(maybe);
    await tester.pump();
    expect(calls, 2);
    expect(find.text('That wasn’t saved.'), findsNothing);
  });

  test('every choice maps to a recordProgramFunctionRsvp status', () {
    expect(
      [for (final r in hostProgramAnswerChoices) hostProgramRsvpStatus(r)],
      ['attending', 'maybe', 'declined', 'pending'],
    );
  });
}
