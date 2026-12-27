import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'staff_fixtures.dart';

/// An invite to the boards' wedding weekend, waiting for the signed-in person.
ProgramStaffInvite staffInvite() => ProgramStaffInvite(
  id: 'invite-1',
  programId: staffProgramId,
  programTitle: 'Aditi and Kabir’s wedding',
  organizerName: 'Meher Shah Weddings',
  phone: '+919820000000',
  name: 'Pooja',
  duties: const [ProgramStaffDuty.hotelDesk],
  expiresAt: staffDayNow.add(const Duration(days: 14)),
);

/// Stands in for the page that accepts an invite: it shows the program and
/// the invite it was opened with.
GoRoute staffInviteJobRoute() => GoRoute(
  path: Routes.hostWorkProgramScreen.path,
  name: Routes.hostWorkProgramScreen.name,
  builder: (_, state) => Scaffold(
    body: Text(
      'job ${state.pathParameters['programId']} '
      '${state.uri.queryParameters['invite'] ?? 'open'}',
    ),
  ),
);

/// The planner's team: one person running the program and one at the door.
final plannerStaff = ProgramStaffList(
  programId: staffProgramId,
  members: [
    for (final (uid, name, duty) in const [
      ('meher', 'Meher Shah', ProgramStaffDuty.programAdmin),
      ('dev', 'Dev Patel', ProgramStaffDuty.functionCheckIn),
    ])
      ProgramStaffMember(
        uid: uid,
        displayName: name,
        phoneLastFour: '0000',
        duties: [
          ProgramDutyAssignment(
            duty: duty,
            pickupPointIds: const {},
            hotelIds: const {},
            functionIds: const {},
          ),
        ],
        status: ProgramStaffStatus.active,
        expiresAt: staffDayNow.add(const Duration(days: 30)),
        revision: 1,
      ),
  ],
);
