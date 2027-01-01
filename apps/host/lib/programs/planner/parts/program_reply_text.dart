import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What one guest answered, in words: a line for each answer with the
/// functions it is for, such as "No reply: Haldi". What still needs asking
/// comes first.
class ProgramReplyText extends StatelessWidget {
  const ProgramReplyText({
    super.key,
    required this.names,
    required this.replies,
  });

  /// The functions, and the guest's answer for each, in the same order.
  final List<String> names;
  final List<HostProgramReply> replies;

  static const _order = [
    HostProgramReply.noReply,
    HostProgramReply.maybe,
    HostProgramReply.coming,
    HostProgramReply.declined,
    HostProgramReply.notInvited,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String label(HostProgramReply reply) => switch (reply) {
      HostProgramReply.coming => l10n.staffGuestsComing,
      HostProgramReply.maybe => l10n.hostProgramKeyMaybe,
      HostProgramReply.declined => l10n.hostProgramKeyNone,
      HostProgramReply.noReply => l10n.hostProgramKeyNoReply,
      HostProgramReply.notInvited => l10n.hostProgramKeyNotInvited,
    };
    final given = replies.toSet();
    return ProgramAnswerLinesText(
      lines: [
        for (final reply in _order)
          if (given.contains(reply))
            if (given.length > 1)
              l10n.staffGuestsAnswer(
                answer: label(reply),
                functions: [
                  for (final (index, answer) in replies.indexed)
                    if (answer == reply) names[index],
                ].join(', '),
              )
            else if (reply == HostProgramReply.coming && names.length > 1)
              l10n.staffGuestsComingToAll
            else
              label(reply),
      ],
    );
  }
}

/// What one household answered, in words: a line for each answer with the
/// functions it is for. "Coming" is everyone in it; where only some are, the function says how
/// many: "Some of them: Haldi 3/4".
class ProgramHouseholdReplyText extends StatelessWidget {
  const ProgramHouseholdReplyText({
    super.key,
    required this.names,
    required this.cells,
  });

  /// The functions, and the household's answer for each, in the same order.
  final List<String> names;
  final List<HostProgramCell> cells;

  static const _order = [
    HostProgramCellKind.noReply,
    HostProgramCellKind.maybe,
    HostProgramCellKind.some,
    HostProgramCellKind.everyone,
    HostProgramCellKind.none,
    HostProgramCellKind.notInvited,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String label(HostProgramCellKind kind) => switch (kind) {
      HostProgramCellKind.everyone => l10n.staffGuestsComing,
      HostProgramCellKind.some => l10n.hostProgramKeySome,
      HostProgramCellKind.maybe => l10n.hostProgramKeyMaybe,
      HostProgramCellKind.noReply => l10n.hostProgramKeyNoReply,
      HostProgramCellKind.none => l10n.hostProgramKeyNone,
      HostProgramCellKind.notInvited => l10n.hostProgramKeyNotInvited,
    };
    final given = {for (final cell in cells) cell.kind};
    return ProgramAnswerLinesText(
      lines: [
        for (final kind in _order)
          if (given.contains(kind))
            l10n.staffGuestsAnswer(
              answer: label(kind),
              functions: [
                for (final (index, cell) in cells.indexed)
                  if (cell.kind == kind)
                    kind == HostProgramCellKind.some
                        ? '${names[index]} ${l10n.hostProgramCellCount(coming: cell.coming, invited: cell.invited)}'
                        : names[index],
              ].join(', '),
            ),
      ],
    );
  }
}

/// The lines under a name, each answer on its own.
class ProgramAnswerLinesText extends StatelessWidget {
  const ProgramAnswerLinesText({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => CatchText(
    lines.join('\n'),
    variant: CatchTextVariant.bodySmall,
    tone: CatchTextTone.secondary,
  );
}
