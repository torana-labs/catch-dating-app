import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';
import 'planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('an empty plan offers messages that open filled in', (
    tester,
  ) async {
    ProgramReadyMessage? opened;
    var late = 0;
    Future<void> pump({VoidCallback? onPlan}) => pumpPlannerBody(
      tester,
      HostProgramMessagesBody(
        status: HostProgramStatus.ready,
        messages: const ProgramPlannedMessages(messages: []),
        functions: plannerState.functions,
        hotels: const [ProgramHotel(hotelId: 'lake', name: 'Lake Palace')],
        onOpen: (_) {},
        onPlan: onPlan,
        onReadyMade: (message) => opened = message,
        onLateArrivals: () => late++,
        onRetry: () {},
        now: DateTime(2020),
      ),
    );
    await pump(onPlan: () {});
    expect(find.text('Ask everyone to reply'), findsOneWidget);
    // The first four show until the host asks for the rest.
    expect(find.text('Sangeet starts soon'), findsNothing);
    await tester.tap(find.textContaining(RegExp(r'^Show \d+ more$')));
    await tester.pump();
    await tester.tap(find.text('Sangeet starts soon'));
    expect(opened?.template, ProgramMessageTemplate.functionStarting);
    expect(opened?.function?.functionId, 'sangeet');
    await tester.tap(find.text('Cars for Sangeet'));
    expect(opened?.template, ProgramMessageTemplate.transportReady);
    await tester.tap(find.text('Late arrivals'));
    expect(late, 1);

    // Someone who cannot plan messages is offered none.
    await pump();
    expect(find.text('Ready-made'), findsNothing);
  });

  testWidgets('the schedule says which functions overlap', (tester) async {
    final sangeet = plannerState.function('sangeet')!;
    final detail = plannerState.detail!;
    String? opened;
    await pumpPlannerBody(
      tester,
      HostProgramBody(
        state: HostProgramState(
          status: HostProgramStatus.ready,
          detail: OrganizerProgramDetail(
            program: detail.program,
            functions: [
              sangeet,
              OrganizerFunctionDetail(
                functionId: 'afterparty',
                name: 'After party',
                startsAt: sangeet.endsAt.subtract(const Duration(minutes: 80)),
                endsAt: sangeet.endsAt.add(const Duration(hours: 2)),
                venueName: sangeet.venueName,
                status: ProgramFunctionStatus.scheduled,
                invitationMode: 'everyone',
                checkInEnabled: true,
                revision: 1,
              ),
            ],
            pickupPoints: const [],
            hotels: const [],
            counts: detail.counts,
          ),
        ),
        onOpenFunction: (function) => opened = function.functionId,
        onAddFunction: () {},
        onWaiting: () {},
        onRetry: () {},
      ),
    );
    expect(find.text('Check your schedule'), findsOneWidget);
    expect(
      find.text('For 1 hour 20 minutes. Change one of the times.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Sangeet and After party overlap'));
    expect(opened, 'afterparty');
  });
}
