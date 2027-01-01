import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/staff/staff_guests_state.dart';
import 'package:catch_l10n/l10n.dart';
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

  /// What still needs asking comes first.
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
    final answers = <HostProgramReply, List<String>>{};
    for (final function in state.functions) {
      answers
          .putIfAbsent(state.reply(guest, function), () => [])
          .add(function.name);
    }
    final lines = [
      for (final reply in _order)
        if (answers[reply] case final names?)
          if (answers.length > 1)
            l10n.staffGuestsAnswer(
              answer: _label(l10n, reply),
              functions: names.join(', '),
            )
          else if (reply == HostProgramReply.coming && names.length > 1)
            l10n.staffGuestsComingToAll
          else
            _label(l10n, reply),
    ];
    return CatchIndexRow(
      title: guest.displayName,
      titleMaxLines: 2,
      marker: state.waitsFor(guest) ? CatchIndexRowTone.warning : null,
      footer: lines.isEmpty
          ? null
          : CatchText(
              lines.join('\n'),
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
      onTap: onTap,
      end: const CatchRowEnd.opens(),
    );
  }
}

String _label(AppLocalizations l10n, HostProgramReply reply) => switch (reply) {
  HostProgramReply.coming => l10n.staffGuestsComing,
  HostProgramReply.maybe => l10n.hostProgramKeyMaybe,
  HostProgramReply.declined => l10n.hostProgramKeyNone,
  HostProgramReply.noReply => l10n.hostProgramKeyNoReply,
  HostProgramReply.notInvited => l10n.hostProgramKeyNotInvited,
};
