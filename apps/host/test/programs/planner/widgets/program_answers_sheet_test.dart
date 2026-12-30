import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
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
        answers: CatchFilled.of(_answers)!,
        onAnswer: (functionId, reply) async {
          recorded.add((functionId, reply));
          return true;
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

  testWidgets('a failed write keeps the old answer', (tester) async {
    var calls = 0;
    var succeed = false;
    await pumpPlannerBody(
      tester,
      HostProgramAnswersSheet(
        guestName: 'Kamla Mehra',
        answers: CatchFilled.of(_answers)!,
        onAnswer: (_, _) async {
          calls++;
          return succeed;
        },
      ),
    );
    final maybe = find.byKey(
      const ValueKey('host-programme-answer-sangeet-maybe'),
    );
    await tester.tap(maybe);
    await tester.pump();
    // The failed answer was not kept, so choosing it again writes again;
    // once it is saved, choosing it again does nothing.
    succeed = true;
    await tester.tap(maybe);
    await tester.pump();
    await tester.tap(maybe);
    await tester.pump();
    expect(calls, 2);
  });

  test('every choice maps to a recordProgramFunctionRsvp status', () {
    expect(
      [for (final r in hostProgramAnswerChoices) hostProgramRsvpStatus(r)],
      ['attending', 'maybe', 'declined', 'pending'],
    );
  });
}
