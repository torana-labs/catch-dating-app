import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';

/// What one guest answered, in one line: "Coming to all 4", or only what is not
/// a yes, such as "No reply: Haldi · Not coming: Reception". A function they
/// are not invited to is left out. Empty while there are no functions.
///
/// With [all] it says every answer, for a page about these people alone.
String programReplyLine(
  AppLocalizations l10n, {
  required List<String> names,
  required List<HostProgramReply> replies,
  bool all = false,
}) => _line(
  l10n,
  order: [
    HostProgramReply.noReply,
    HostProgramReply.maybe,
    HostProgramReply.declined,
    if (all && replies.toSet().length > 1) ...[
      HostProgramReply.coming,
      HostProgramReply.notInvited,
    ],
  ],
  noFunctions: names.isEmpty,
  answers: [
    for (final (index, reply) in replies.indexed)
      if (all || reply != HostProgramReply.notInvited) (reply, names[index]),
  ],
  label: (reply) => switch (reply) {
    HostProgramReply.coming => l10n.staffGuestsComing,
    HostProgramReply.maybe => l10n.hostProgramCellMaybe,
    HostProgramReply.declined => l10n.hostProgramKeyNone,
    HostProgramReply.noReply => l10n.hostProgramKeyNoReply,
    HostProgramReply.notInvited => l10n.hostProgramKeyNotInvited,
  },
);

/// What one household answered, in one line, like [programReplyLine]. Where
/// only some of them are coming it says how many: "Some of them: Haldi 3/4".
/// A function someone has still to answer for counts as no reply, as in the
/// filter.
String programHouseholdReplyLine(
  AppLocalizations l10n, {
  required List<String> names,
  required List<HostProgramCell> cells,
}) => _line(
  l10n,
  order: const [
    HostProgramCellKind.noReply,
    HostProgramCellKind.maybe,
    HostProgramCellKind.some,
    HostProgramCellKind.none,
  ],
  noFunctions: names.isEmpty,
  answers: [
    for (final (index, cell) in cells.indexed)
      if (cell.noReply > 0)
        (HostProgramCellKind.noReply, names[index])
      else if (cell.kind != HostProgramCellKind.notInvited)
        (
          cell.kind,
          cell.kind == HostProgramCellKind.some
              ? '${names[index]} ${l10n.hostProgramCellCount(coming: cell.coming, invited: cell.invited)}'
              : names[index],
        ),
  ],
  label: (kind) => switch (kind) {
    HostProgramCellKind.everyone => l10n.staffGuestsComing,
    HostProgramCellKind.some => l10n.hostProgramKeySome,
    HostProgramCellKind.maybe => l10n.hostProgramCellMaybe,
    HostProgramCellKind.noReply => l10n.hostProgramKeyNoReply,
    HostProgramCellKind.none => l10n.hostProgramKeyNone,
    HostProgramCellKind.notInvited => l10n.hostProgramKeyNotInvited,
  },
);

/// [order] holds every answer that is not a yes, the most pressing first.
String _line<T>(
  AppLocalizations l10n, {
  required List<T> order,
  required bool noFunctions,
  required List<(T, String)> answers,
  required String Function(T answer) label,
}) {
  if (noFunctions) return '';
  if (answers.isEmpty) return l10n.hostProgramKeyNotInvited;
  final given = {for (final (answer, _) in answers) answer};
  final open = order.where(given.contains).toList();
  if (open.isEmpty) return l10n.staffGuestsComingToAll(count: answers.length);
  // The same answer everywhere needs no names, except how many are coming.
  if (given.length == 1 && open.single != HostProgramCellKind.some) {
    return label(open.single);
  }
  return [
    for (final answer in open)
      l10n.staffGuestsAnswer(
        answer: label(answer),
        functions: [
          for (final (one, name) in answers)
            if (one == answer) name,
        ].join(', '),
      ),
  ].join(' · ');
}
