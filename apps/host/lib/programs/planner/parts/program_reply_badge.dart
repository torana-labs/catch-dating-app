import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';

/// A household's answer for one function as the grid's badge: "4/4" when
/// everyone invited is coming, "3/4" when some are, "Maybe", "?" for no
/// reply and "–" when nobody there was invited. Only a missing reply is in a
/// strong color: it is the one the host still has to ask for.
CatchBadge programCellBadge(AppLocalizations l10n, HostProgramCell cell) {
  final count = l10n.hostProgramCellCount(
    coming: cell.coming,
    invited: cell.invited,
  );
  return switch (cell.kind) {
    HostProgramCellKind.everyone => CatchBadge(
      label: count,
      tone: CatchBadgeTone.success,
      semanticLabel: l10n.hostProgramKeyEveryone,
    ),
    HostProgramCellKind.some => CatchBadge(
      label: count,
      tone: CatchBadgeTone.success,
      semanticLabel: l10n.hostProgramKeySome,
    ),
    HostProgramCellKind.maybe => CatchBadge(
      label: l10n.hostProgramCellMaybe,
      tone: CatchBadgeTone.warning,
      semanticLabel: l10n.hostProgramKeyMaybe,
    ),
    HostProgramCellKind.noReply => CatchBadge(
      label: l10n.hostProgramCellNoReply,
      tone: CatchBadgeTone.warning,
      emphasis: CatchBadgeEmphasis.solid,
      semanticLabel: l10n.hostProgramKeyNoReply,
    ),
    HostProgramCellKind.none => CatchBadge(
      label: count,
      semanticLabel: l10n.hostProgramKeyNone,
    ),
    HostProgramCellKind.notInvited => CatchBadge(
      label: l10n.hostProgramCellNotInvited,
      semanticLabel: l10n.hostProgramKeyNotInvited,
    ),
  };
}

/// One guest's answer for one function as a badge: Yes, Maybe, No, "?" or
/// "–".
CatchBadge programReplyBadge(AppLocalizations l10n, HostProgramReply reply) =>
    switch (reply) {
      HostProgramReply.coming => CatchBadge(
        label: l10n.hostProgramReplyYes,
        tone: CatchBadgeTone.success,
      ),
      HostProgramReply.maybe => CatchBadge(
        label: l10n.hostProgramCellMaybe,
        tone: CatchBadgeTone.warning,
      ),
      HostProgramReply.declined => CatchBadge(label: l10n.hostProgramReplyNo),
      HostProgramReply.noReply => CatchBadge(
        label: l10n.hostProgramCellNoReply,
        tone: CatchBadgeTone.warning,
        emphasis: CatchBadgeEmphasis.solid,
        semanticLabel: l10n.hostProgramKeyNoReply,
      ),
      HostProgramReply.notInvited => CatchBadge(
        label: l10n.hostProgramCellNotInvited,
        semanticLabel: l10n.hostProgramKeyNotInvited,
      ),
    };
