import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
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
  });

  final HostProgramPerson person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final about = [?person.household, ...person.groups];
    return CatchIndexRow(
      title: person.guest.displayName,
      subtitle: about.isEmpty ? null : about.join(' · '),
      footer: person.replies.isEmpty
          ? null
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
