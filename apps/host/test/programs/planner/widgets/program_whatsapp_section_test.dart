import 'dart:async';

import 'package:catch_host_app/programs/planner/program_message_body.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_whatsapp_section.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/programs/planner_fixtures.dart';
import '../planner_test_pump.dart';

const _wedding = 'Did these families agree to hear from you on WhatsApp?';
const _company = 'Did these people agree to hear from you on WhatsApp?';
final _agreed = find.text('They agreed');

Widget _message({
  ProgramWhatsappConfirmation whatsapp = ProgramWhatsappConfirmation.notAsked,
  ProgramKind kind = ProgramKind.wedding,
  ProgramMessageTemplate template = ProgramMessageTemplate.functionStarting,
}) => HostProgramMessageBody(
  draft: ProgramMessageDraft(
    anchorKind: ProgramMessageAnchorKind.function,
    anchorId: 'sangeet',
    offsetMinutes: -30,
    scheduledAt: null,
    audience: ProgramMessageAudience.coming,
    template: template,
    name: '',
  ),
  functions: plannerState.functions,
  flights: const [],
  hostName: 'Aditi and Kabir',
  hasSender: true,
  kind: kind,
  whatsapp: whatsapp,
  onConfirmWhatsapp: (_) async {},
  onChanged: (_) {},
  today: plannerNow,
);

void main() {
  for (final (kind, question, version) in [
    (ProgramKind.wedding, _wedding, 'wedding-whatsapp-v1'),
    (ProgramKind.corporate, _company, 'company-whatsapp-v1'),
  ]) {
    testWidgets('a ${kind.name} host confirms once', (tester) async {
      final sent = <String>[];
      final answer = Completer<void>();
      await pumpPlannerBody(
        tester,
        HostProgramWhatsappSection(
          kind: kind,
          onConfirm: (version) {
            sent.add(version);
            return answer.future;
          },
        ),
      );
      expect(find.text(question), findsOneWidget);
      final button = tester.getCenter(_agreed);
      await tester.tapAt(button);
      await tester.pump();
      await tester.tapAt(button);
      await tester.pump();
      expect(sent, [version], reason: 'a second tap sends nothing more');
      answer.complete();
      await pumpFeatureUi(tester);
      await tester.tapAt(button);
      await tester.pump();
      expect(sent, [version], reason: 'busy until the page leaves it out');
    });
  }

  testWidgets('a lost answer keeps the question and can be sent again', (
    tester,
  ) async {
    var tries = 0;
    await pumpPlannerBody(
      tester,
      HostProgramWhatsappSection(
        kind: ProgramKind.wedding,
        onConfirm: (_) async {
          if (++tries == 1) throw StateError('No answer');
        },
      ),
    );
    await tester.tap(_agreed);
    await pumpFeatureUi(tester);
    expect(find.text(_wedding), findsOneWidget);
    await tester.tap(_agreed);
    await pumpFeatureUi(tester);
    expect(tries, 2);
  });

  testWidgets('a message asks and says who gets it only where it is held', (
    tester,
  ) async {
    await pumpPlannerBody(tester, _message());
    expect(find.text(_wedding), findsNothing);
    expect(find.textContaining('guests who agreed'), findsOneWidget);

    await pumpPlannerBody(
      tester,
      _message(whatsapp: const ProgramWhatsappConfirmation(required: true)),
    );
    expect(find.text(_wedding), findsOneWidget);
    expect(
      find.textContaining('families you confirmed'),
      findsNothing,
      reason: 'nobody confirmed yet',
    );
    expect(find.textContaining('guests who agreed'), findsOneWidget);

    await pumpPlannerBody(
      tester,
      _message(
        whatsapp: ProgramWhatsappConfirmation(
          required: true,
          confirmedAt: DateTime(2026, 11),
        ),
      ),
    );
    expect(find.text(_wedding), findsNothing);
    expect(
      find.text(
        'Messages wait until morning during quiet hours. They go to the '
        'families you confirmed, and never to a household that said no to '
        'WhatsApp.',
      ),
      findsOneWidget,
    );

    await pumpPlannerBody(
      tester,
      _message(
        kind: ProgramKind.corporate,
        template: ProgramMessageTemplate.transportReady,
        whatsapp: ProgramWhatsappConfirmation(
          required: true,
          confirmedAt: DateTime(2026, 11),
        ),
      ),
    );
    expect(find.text(_company), findsNothing);
    expect(
      find.text(
        'This goes out even at night, because the cars won’t wait. It goes to '
        'the people you confirmed, and never to someone who said no to '
        'WhatsApp.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the list says how many were not sent, and why', (tester) async {
    await pumpPlannerBody(
      tester,
      HostProgramMessagesBody(
        status: HostProgramStatus.ready,
        messages: const ProgramPlannedMessages(
          messages: [
            ProgramPlannedMessage(
              momentId: 'held',
              name: 'Save the date',
              revision: 1,
              anchorKind: ProgramMessageAnchorKind.date,
              anchorId: null,
              state: ProgramMessageState.sent,
              sentCount: 2,
              unconfirmedCount: 3,
              nextRunAt: null,
              scheduledAt: null,
              offsetMinutes: null,
              audience: ProgramMessageAudience.everyone,
              audienceFunctionId: null,
              template: ProgramMessageTemplate.getReady,
            ),
          ],
        ),
        functions: const [],
        hotels: const [],
        onOpen: (_) {},
        onPlan: () {},
        onReadyMade: (_) {},
        onLateArrivals: () {},
        onRetry: () {},
        now: plannerNow,
      ),
    );
    expect(
      find.textContaining('3 not sent: you hadn’t confirmed that they agreed'),
      findsOneWidget,
    );
    expect(find.textContaining('Sent to 2'), findsOneWidget);
  });
}
