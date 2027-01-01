import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One person waiting for an answer, with the three piles to put them in.
/// The pile they are in is chosen; choosing it again puts them back to sort.
class HostApplicationSortRow extends StatelessWidget {
  const HostApplicationSortRow({
    super.key,
    required this.entry,
    required this.pile,
    required this.now,
    required this.onOpen,
    required this.onMove,
  });

  final HostFormInboxEntry entry;
  final HostApplicationPile? pile;

  /// The clock "2 days ago" reads from.
  final DateTime now;
  final VoidCallback onOpen;
  final ValueChanged<HostApplicationPile?> onMove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = hostFormEntryName(entry) ?? l10n.hostFormsAnonymous;
    final answers = hostFormEntryAnswers(entry);
    return CatchIndexRow(
      title: name,
      subtitle: answers.isEmpty ? null : answers,
      meta: hostFormAgo(l10n, entry.submittedAt, now),
      leading: CatchAvatar.system(size: CatchAvatarSize.md, name: name),
      density: CatchIndexRowSize.compact,
      onTap: onOpen,
      end: hostPileRowEnd(
        l10n,
        id: entry.application!.applicationId,
        name: name,
        pile: pile,
        onMove: onMove,
      ),
    );
  }
}

/// The three piles under a person's row. The one they are in is chosen;
/// choosing it again puts them back to sort.
CatchRowEnd hostPileRowEnd(
  AppLocalizations l10n, {
  required String id,
  required String name,
  required HostApplicationPile? pile,
  required ValueChanged<HostApplicationPile?> onMove,
}) => CatchRowEnd.choice([
  for (final choice in hostSortChoices)
    CatchChip.selectable(
      key: ValueKey<String>('host-sort-$id-${choice.name}'),
      label: hostPileText(l10n, choice),
      selected: pile == choice,
      contractExemption:
          'Goes out as the pile of a sort callable, which validates it.',
      semanticsLabel: l10n.hostSortMovePerson(
        name: name,
        pile: hostPileText(l10n, choice),
      ),
      onChanged: (chosen) => onMove(chosen ? choice : null),
    ),
]);
