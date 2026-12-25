/// Copy waiting to move into `packages/l10n/lib/app_en.arb`. Each member is
/// named exactly like the key it becomes.
abstract final class PendingHostCopy {
  // A person's page.
  static const hostPeopleEditNote = 'Edit note';
  static String hostPeopleNoteEdited({required String date}) => 'Edited $date';
  static const hostPeopleLogCall = 'Log a call';
  static const hostPeopleCallOutcome = 'What happened';
  static const hostPeopleCallReached = 'Spoke to them';
  static const hostPeopleCallNoAnswer = 'No answer';
  static const hostPeopleCallLeftMessage = 'Left a message';
  static const hostPeopleCallWrongNumber = 'Wrong number';
  static const hostPeopleCallLogged = 'Call logged';
  static const hostPeopleChangeDetails = 'Change details';
  static const hostPeopleContactDetailsHelp =
      'You can change the number and email only for people your team added '
      'by hand.';
  static const hostPeopleRemoveBody =
      'They leave your People list, saved groups and group messages, and stay '
      'off even if they book again. Their bookings, payments and notes are '
      'kept, and they aren’t told. You can’t bring them back in the app.';
  static String hostPeopleRemoved({required String name}) =>
      '$name is removed from People';

  // The form builder.
  static String hostFormsQuestionRemoveChoice({required String choice}) =>
      'Remove $choice';

  // Programs.
  static const hostProgramsHomeRestore = 'Restore';
  static String hostProgramsHomeRestoreNamed({required String name}) =>
      'Restore $name';
  static String hostProgramsHomeRestoreBy({required String date}) =>
      'Restore by $date';
  static String hostProgramsHomeRestored({required String name}) =>
      '$name is restored';
  static const hostProgramTeamInviteCancel = 'Cancel invite';
  static String hostProgramTeamInviteCanceled({required String name}) =>
      '$name’s invite is canceled';
  static String hostProgramTeamInviteUsed({required String name}) =>
      '$name’s invite was already used or canceled';
}
