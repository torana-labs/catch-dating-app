import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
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

  /// Records [reply] for the function; answers null, or why the write
  /// failed: the sheet then keeps the old answer and says so.
  final Future<String?> Function(String functionId, HostProgramReply reply)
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

  /// The answer picked last for a function, while it is on its way.
  final Map<String, ({int pick, HostProgramReply reply})> _picked = {};
  int _picks = 0;

  /// Functions save side by side. For one of them the next answer waits for
  /// the one before, so the last one picked is the one that stays.
  final Map<String, WritesInTurn<String?>> _saves = {};

  /// Why the last answer for a function was not recorded.
  final Map<String, String> _failed = {};

  Future<void> _choose(String functionId, HostProgramReply reply) async {
    if ((_picked[functionId]?.reply ?? _replies[functionId]) == reply) return;
    final pick = ++_picks;
    setState(() {
      _picked[functionId] = (pick: pick, reply: reply);
      _failed.remove(functionId);
    });
    // Taken now: an answer that waits still goes out if the sheet is closed.
    final onAnswer = widget.onAnswer;
    final error = await _saves
        .putIfAbsent(functionId, WritesInTurn<String?>.new)
        .run(() => onAnswer(functionId, reply), action: reply);
    if (!mounted) return;
    setState(() {
      if (error == null) _replies[functionId] = reply;
      if (_picked[functionId]?.pick != pick) return;
      _picked.remove(functionId);
      if (error != null) _failed[functionId] = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final answer in widget.answers)
              CatchControlField(
                key: ValueKey<String>(
                  'host-programme-answer-${answer.functionId}',
                ),
                label: answer.name,
                error: _failed[answer.functionId],
                child: CatchAnswerInput<HostProgramReply>(
                  options: [
                    for (final reply in hostProgramAnswerChoices)
                      CatchOption(
                        value: reply,
                        label: switch (reply) {
                          HostProgramReply.coming => l10n.hostProgramReplyYes,
                          HostProgramReply.maybe => l10n.hostProgramCellMaybe,
                          HostProgramReply.declined => l10n.hostProgramReplyNo,
                          _ => l10n.hostProgramKeyNoReply,
                        },
                      ),
                  ],
                  value:
                      _picked[answer.functionId]?.reply ??
                      _replies[answer.functionId],
                  onChanged: (reply) => _choose(answer.functionId, reply),
                  optionKeyBuilder: (reply) => ValueKey<String>(
                    'host-programme-answer-${answer.functionId}-${reply.name}',
                  ),
                ),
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
              onPressed: widget.onEditDetails,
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
