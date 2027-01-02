import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_staff_member_sheet.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// One wedding guest's answers, opened from a household on the planner.

@widgetbook.UseCase(
  name: 'A guest with mixed answers',
  type: HostProgramAnswersSheet,
  path: '[P1 product surfaces]/Host/Programmes',
)
Widget hostProgramAnswersSheetUseCase(BuildContext context) => CatchRoot(
  format: CatchFormat.nightsOut,
  child: Align(
    alignment: Alignment.bottomCenter,
    child: HostProgramAnswersSheet(
      guestName: 'Kamla Mehra',
      household: 'The Mehra family',
      answers: const [
        HostProgramAnswer(
          functionId: 'mehendi',
          name: 'Mehendi',
          reply: HostProgramReply.coming,
        ),
        HostProgramAnswer(
          functionId: 'sangeet',
          name: 'Sangeet',
          reply: HostProgramReply.maybe,
        ),
        HostProgramAnswer(
          functionId: 'haldi',
          name: 'Haldi',
          reply: HostProgramReply.noReply,
        ),
        HostProgramAnswer(
          functionId: 'reception',
          name: 'Reception',
          reply: HostProgramReply.notInvited,
        ),
      ],
      onAnswer: (_, _) async => null,
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Someone on the door',
  type: HostProgramStaffMemberSheet,
  path: '[P1 product surfaces]/Host/Programmes',
)
Widget hostProgramStaffMemberSheetUseCase(BuildContext context) => CatchRoot(
  format: CatchFormat.nightsOut,
  child: Align(
    alignment: Alignment.bottomCenter,
    child: HostProgramStaffMemberSheet(
      member: ProgramStaffMember(
        uid: 'dev',
        displayName: 'Dev Patel',
        phoneLastFour: '0000',
        duties: const [
          ProgramDutyAssignment(
            duty: ProgramStaffDuty.functionCheckIn,
            pickupPointIds: {},
            hotelIds: {},
            functionIds: {},
          ),
        ],
        status: ProgramStaffStatus.active,
        expiresAt: DateTime(2026, 12, 14),
        revision: 1,
      ),
      onRemove: () async => null,
    ),
  ),
);
