import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_text.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One household in the reply grid: its name, side and groups, how many
/// guests it holds, and one badge per function underneath.
class ProgramHouseholdReplyRow extends StatelessWidget {
  const ProgramHouseholdReplyRow({
    super.key,
    required this.household,
    required this.onTap,
    this.names,
  });

  final HostProgramHousehold household;
  final VoidCallback? onTap;

  /// The functions, where the grid has no room: the answers are then in words.
  final List<String>? names;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchIndexRow(
      title: household.label,
      subtitle: household.groups.isEmpty ? null : household.groups.join(' · '),
      end: CatchRowEnd.value(
        l10n.hostProgramGuestCount(count: household.members.length),
      ),
      footer: household.cells.isEmpty
          ? null
          : names != null
          ? ProgramHouseholdReplyText(names: names!, cells: household.cells)
          : CatchStack.gridLine(
              gap: CatchStackGap.g4,
              children: [
                for (final cell in household.cells)
                  programCellBadge(l10n, cell),
              ],
            ),
      onTap: onTap,
    );
  }
}

/// The function names over the grid's badges, cut to fit their column.
class ProgramGridHeader extends StatelessWidget {
  const ProgramGridHeader({super.key, required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) => CatchStack.gridLine(
    gap: CatchStackGap.g4,
    children: [
      for (final name in names)
        CatchText(
          name,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          maxLines: 1,
        ),
    ],
  );
}

/// The reply key: what each badge in the grid means.
class ProgramReplyKeyRow extends StatelessWidget {
  const ProgramReplyKeyRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const sample = HostProgramCell(
      kind: HostProgramCellKind.everyone,
      coming: 4,
      invited: 4,
    );
    final entries = [
      (sample, l10n.hostProgramKeyEveryone),
      (
        const HostProgramCell(
          kind: HostProgramCellKind.some,
          coming: 3,
          invited: 4,
        ),
        l10n.hostProgramKeySome,
      ),
      (
        const HostProgramCell(
          kind: HostProgramCellKind.maybe,
          coming: 0,
          invited: 4,
        ),
        l10n.hostProgramKeyMaybe,
      ),
      (
        const HostProgramCell(
          kind: HostProgramCellKind.noReply,
          coming: 0,
          invited: 4,
        ),
        l10n.hostProgramKeyNoReply,
      ),
      (
        const HostProgramCell(
          kind: HostProgramCellKind.notInvited,
          coming: 0,
          invited: 0,
        ),
        l10n.hostProgramKeyNotInvited,
      ),
    ];
    return CatchStack(
      direction: CatchStackDirection.row,
      wrap: true,
      children: [
        for (final (cell, label) in entries)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g4,
            align: CatchStackAlign.center,
            wrap: true,
            children: [
              programCellBadge(l10n, cell),
              CatchText(
                label,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
      ],
    );
  }
}
