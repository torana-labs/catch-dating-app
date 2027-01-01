import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One function's row in the answers sheet: its name and what the guest
/// answered for it.
@immutable
class HostProgramAnswer {
  const HostProgramAnswer({
    required this.functionId,
    required this.name,
    required this.reply,
  });

  final String functionId;
  final String name;
  final HostProgramReply reply;
}

/// One guest's answer for every function, each changeable: Yes, Maybe, No
/// or No reply. A change goes to [onAnswer] at once, which records it with
/// `recordProgramFunctionRsvp`; a function the guest was not invited to
/// takes an answer too, the way the old guest list allowed.
class HostProgramAnswersSheet extends StatefulWidget {
  const HostProgramAnswersSheet({
    super.key,
    required this.guestName,
    required this.answers,
    required this.onAnswer,
    this.household,
    this.onEditDetails,
  });

  final String guestName;
  final String? household;
  final List<HostProgramAnswer> answers;

  /// Records [reply] for the function; completes with false when the write
  /// failed, so the sheet keeps the old answer.
  final Future<bool> Function(String functionId, HostProgramReply reply)
  onAnswer;

  /// Opens the guest's name, phone, household and groups; null hides it.
  final VoidCallback? onEditDetails;

  @override
  State<HostProgramAnswersSheet> createState() =>
      _HostProgramAnswersSheetState();
}

class _HostProgramAnswersSheetState extends State<HostProgramAnswersSheet> {
  late final Map<String, HostProgramReply> _replies = {
    for (final answer in widget.answers) answer.functionId: answer.reply,
  };
  String? _saving;

  Future<void> _choose(String functionId, HostProgramReply reply) async {
    if (_saving != null || _replies[functionId] == reply) return;
    setState(() => _saving = functionId);
    // provider-graph: ownership-widget-async-callback:_HostProgramAnswersSheetState._choose:await:widget.onAnswer watch CAT156 -- The sheet holds only which answer is being saved and the answers it shows; the caller's command owns the write and its error, and a failed write leaves the old answer.
    final saved = await widget.onAnswer(functionId, reply);
    if (!mounted) return;
    setState(() {
      _saving = null;
      if (saved) _replies[functionId] = reply;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final answer in widget.answers)
              CatchStack(
                key: ValueKey<String>(
                  'host-programme-answer-${answer.functionId}',
                ),
                gap: CatchStackGap.g6,
                children: [
                  CatchText(answer.name, variant: CatchTextVariant.labelAction),
                  CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g6,
                    wrap: true,
                    children: [
                      for (final reply in hostProgramAnswerChoices)
                        CatchChip.choice(
                          key: ValueKey<String>(
                            'host-programme-answer-${answer.functionId}-${reply.name}',
                          ),
                          label: switch (reply) {
                            HostProgramReply.coming => l10n.hostProgramReplyYes,
                            HostProgramReply.maybe => l10n.hostProgramCellMaybe,
                            HostProgramReply.declined =>
                              l10n.hostProgramReplyNo,
                            _ => l10n.hostProgramKeyNoReply,
                          },
                          selected: _replies[answer.functionId] == reply,
                          mode: CatchChipMode.single,
                          size: CatchChipSize.sm,
                          onPressed: _saving != null
                              ? null
                              : () => _choose(answer.functionId, reply),
                        ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ],
      key: const ValueKey<String>('host-programme-answers-sheet'),
      title: widget.guestName,
      subtitle: widget.household,
      secondary: widget.onEditDetails == null
          ? null
          : CatchDockAction(
              key: const ValueKey<String>('host-program-guest-details'),
              label: l10n.hostProgramGuestEdit,
              onPressed: _saving == null ? widget.onEditDetails : null,
            ),
    );
  }
}

/// The answers a planner can record, in the order the sheet offers them.
const hostProgramAnswerChoices = [
  HostProgramReply.coming,
  HostProgramReply.maybe,
  HostProgramReply.declined,
  HostProgramReply.noReply,
];

/// The `recordProgramFunctionRsvp` status for [reply].
String hostProgramRsvpStatus(HostProgramReply reply) => switch (reply) {
  HostProgramReply.coming => 'attending',
  HostProgramReply.maybe => 'maybe',
  HostProgramReply.declined => 'declined',
  HostProgramReply.noReply || HostProgramReply.notInvited => 'pending',
};
