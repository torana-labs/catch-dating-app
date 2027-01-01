import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_text.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One person on the guest list: their name, household and groups, and one
/// badge per function underneath.
class ProgramGuestReplyRow extends StatelessWidget {
  const ProgramGuestReplyRow({
    super.key,
    required this.person,
    required this.onTap,
    this.names,
  });

  final HostProgramPerson person;
  final VoidCallback? onTap;

  /// The functions, where the grid has no room: the answers are then in words.
  final List<String>? names;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final about = [?person.household, ...person.groups];
    return CatchIndexRow(
      title: person.guest.displayName,
      subtitle: about.isEmpty ? null : about.join(' · '),
      footer: person.replies.isEmpty
          ? null
          : names != null
          ? ProgramReplyText(names: names!, replies: person.replies)
          : CatchStack.gridLine(
              gap: CatchStackGap.g4,
              children: [
                for (final reply in person.replies)
                  programReplyBadge(l10n, reply),
              ],
            ),
      onTap: onTap,
      end: onTap == null ? const CatchRowEnd.none() : const CatchRowEnd.opens(),
    );
  }
}
