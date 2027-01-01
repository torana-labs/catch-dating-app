import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_group_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_household_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/widgets.dart';

// The guest list commands the planner and the staff guest list share:
// change a guest, save a household, save or delete a group, and change a
// guest's answers. Each
// writes through `ProgramWorkspaceController`, then reads the program again.

/// Opens [guest]'s answers, with their details one tap further for someone
/// who manages guests ([canManage]). A program with no functions has nothing
/// to answer, so the details open at once.
Future<void> openHostProgramGuest(
  BuildContext context, {
  required String programId,
  required ProgramGuestRow guest,
  required List<HostProgramAnswer> answers,
  required List<ProgramHouseholdRow> households,
  required List<ProgramGuestGroupRow> groups,
  bool canManage = true,
}) async {
  if (answers.isNotEmpty) {
    final details = await editHostProgramAnswers(
      context,
      programId: programId,
      guest: guest,
      household: households
          .where(
            (household) => household.memberGuestIds.contains(guest.guestId),
          )
          .firstOrNull
          ?.label,
      offerDetails: canManage,
      answers: answers,
    );
    if (!details || !context.mounted) return;
  }
  if (!canManage) return;
  await editHostProgramGuest(
    context,
    programId: programId,
    guest: guest,
    households: households,
    groups: groups,
  );
}

/// [guest]'s answer for every function of [state], as the sheet lists them.
List<HostProgramAnswer> hostProgramAnswers(
  HostProgramState state,
  ProgramGuestRow guest,
) => [
  for (final function in state.functions)
    HostProgramAnswer(
      functionId: function.functionId,
      name: function.name,
      reply: state.reply(guest, function),
    ),
];

/// Opens [guest]'s details and saves only what changed with
/// `upsertProgramGuest`, so an answer given meanwhile stays. The server also updates the household
/// they are the contact of, so its link never goes to an old number.
Future<void> editHostProgramGuest(
  BuildContext context, {
  required String programId,
  required ProgramGuestRow guest,
  required List<ProgramHouseholdRow> households,
  required List<ProgramGuestGroupRow> groups,
}) => showHostProgramSheet<void>(
  context,
  programId: programId,
  builder: (_, save) => HostProgramGuestSheet(
    guest: guest,
    households: households,
    groups: groups,
    onSave: (draft) => save(
      'save a program guest',
      (controller) => controller.updateGuest(
        programId: programId,
        guest: guest,
        displayName: draft.displayName,
        phoneE164: draft.phoneE164,
        backupPhoneE164: draft.backupPhoneE164,
        email: draft.email,
        householdId: draft.householdId,
        groupIds: draft.groupIds,
      ),
    ),
  ),
);

/// Opens [household], or a new one started from [suggestion], and saves it
/// with `upsertProgramHousehold`, fenced by its revision.
Future<void> editHostProgramHousehold(
  BuildContext context, {
  required String programId,
  required ProgramGuestListPage page,
  ProgramHouseholdRow? household,
  HostProgramHouseholdSuggestion? suggestion,
}) {
  final l10n = context.l10n;
  return showHostProgramSheet<void>(
    context,
    programId: programId,
    builder: (_, save) => HostProgramHouseholdSheet(
      guests: page.guests,
      households: page.households,
      household: household,
      label: switch (suggestion?.lastName) {
        final name? => l10n.hostProgramHouseholdSuggestedName(name: name),
        null => '',
      },
      memberGuestIds: [
        for (final guest in suggestion?.guests ?? const <ProgramGuestRow>[])
          guest.guestId,
      ],
      onSave: (draft) => save(
        'save a program household',
        (controller) => controller.upsertHousehold(
          programId: programId,
          householdId: household?.householdId,
          expectedRevision: household?.revision,
          label: draft.label,
          memberGuestIds: draft.memberGuestIds,
          contactGuestId: draft.contactGuestId,
        ),
      ),
    ),
  );
}

/// Opens the group sheet for [group] (null for a new one) and saves it with
/// `upsertProgramGuestGroup`, or deletes it with `deleteProgramGuestGroup`
/// after a confirmation. Both are fenced by the group revision.
Future<void> editHostProgramGroup(
  BuildContext context, {
  required String programId,
  required List<ProgramHotel> hotels,
  ProgramGuestGroupRow? group,
}) => showHostProgramSheet<void>(
  context,
  programId: programId,
  builder: (_, save) => HostProgramGroupSheet(
    hotels: hotels,
    group: group,
    onSave: (draft) => save(
      'save a programme guest group',
      (controller) => controller.upsertGuestGroup(
        programId: programId,
        label: draft.label,
        dimension: draft.dimension,
        groupId: group?.groupId,
        expectedRevision: group?.revision,
        hotelId: draft.hotelId == group?.hotelId ? null : draft.hotelId,
        clearHotel: group?.hotelId != null && draft.hotelId == null,
      ),
    ),
    onDelete: () => save(
      'delete a programme guest group',
      (controller) => controller.deleteGuestGroup(
        programId: programId,
        groupId: group!.groupId,
        expectedRevision: group.revision,
      ),
    ),
  ),
);

/// Opens [guest]'s answers for [answers] and records each change with
/// `recordProgramFunctionRsvp` (an uninvited function takes one too).
/// Returns whether the host asked for the guest's details, which
/// [offerDetails] puts under the answers.
Future<bool> editHostProgramAnswers(
  BuildContext context, {
  required String programId,
  required ProgramGuestRow guest,
  required List<HostProgramAnswer> answers,
  String? household,
  bool offerDetails = false,
}) async =>
    await showHostProgramSheet<bool>(
      context,
      programId: programId,
      builder: (sheet, save) => HostProgramAnswersSheet(
        onEditDetails: offerDetails
            ? () => Navigator.of(sheet).pop(true)
            : null,
        guestName: guest.displayName,
        household: household,
        answers: answers,
        onAnswer: (functionId, reply) => save(
          'record a guest answer',
          (controller) => controller.recordFunctionRsvp(
            programId: programId,
            functionId: functionId,
            guestId: guest.guestId,
            rsvpStatus: hostProgramRsvpStatus(reply),
            allowUninvited: true,
          ),
        ),
      ),
    ) ??
    false;

/// [guest]'s answer for a function from the guest list's join rows, the way
/// the staff guest list reads it: no row is no reply, an uninvited row is
/// not invited.
HostProgramReply hostProgramJoinReply(ProgramFunctionGuestRow? row) {
  if (row == null) return HostProgramReply.noReply;
  if (!row.invited) return HostProgramReply.notInvited;
  return switch (row.rsvpStatus) {
    'attending' => HostProgramReply.coming,
    'maybe' => HostProgramReply.maybe,
    'declined' => HostProgramReply.declined,
    _ => HostProgramReply.noReply,
  };
}
