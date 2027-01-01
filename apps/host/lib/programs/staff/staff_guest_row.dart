import 'package:catch_host_app/programs/planner/parts/program_reply_text.dart';
import 'package:catch_host_app/programs/staff/staff_guests_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One guest on the staff guest list: their name, and in words what they
/// answered for each function. A dot marks a guest who still owes a reply.
class StaffGuestRow extends StatelessWidget {
  const StaffGuestRow({
    super.key,
    required this.state,
    required this.guest,
    required this.onTap,
  });

  final StaffGuestsState state;
  final ProgramGuestRow guest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: guest.displayName,
    titleMaxLines: 2,
    marker: state.waitsFor(guest) ? CatchIndexRowTone.warning : null,
    footer: state.functions.isEmpty
        ? null
        : ProgramReplyText(
            names: [for (final function in state.functions) function.name],
            replies: [
              for (final function in state.functions)
                state.reply(guest, function),
            ],
          ),
    onTap: onTap,
    end: const CatchRowEnd.opens(),
  );
}
