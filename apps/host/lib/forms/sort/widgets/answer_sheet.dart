import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Review and send: who hears now and who does not, before anyone does.
/// Then how it is going, and who still needs the host.
class HostAnswerSheet extends StatefulWidget {
  const HostAnswerSheet({
    super.key,
    required this.people,
    required this.toSort,
    required this.maybe,
    required this.answer,
    required this.onSend,
    required this.onDone,
    this.tally,
    this.letInBody,
    this.notNowBody,
  });

  /// Everyone in the In and Not now piles, by application.
  final Map<String, HostAnswerPerson> people;

  /// How many stay with the team.
  final int toSort;
  final int maybe;

  /// The count as it would be once everyone in is let in.
  final HostApplicationTally? tally;

  /// What each pile's people hear, when it is not what applicants do.
  final String? letInBody;
  final String? notNowBody;

  /// How sending them is going, or went.
  final HostApplicationAnswerState answer;
  final ValueChanged<Map<String, HostAnswerPerson>> onSend;

  /// Puts the result away and closes.
  final VoidCallback onDone;

  @override
  State<HostAnswerSheet> createState() => _HostAnswerSheetState();
}

class _HostAnswerSheetState extends State<HostAnswerSheet> {
  final Set<HostApplicationPile> _held = {};

  /// Faces beside each pile.
  static const _faces = 5;

  Map<String, HostAnswerPerson> _in(HostApplicationPile pile) => {
    for (final MapEntry(:key, :value) in widget.people.entries)
      if (value.pile == pile) key: value,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final answer = widget.answer;
    if (answer.started) {
      return HostAnswerResultSheet(
        answer: answer,
        onRetry: answer.failed.isEmpty
            ? null
            : () => widget.onSend(answer.failed),
        onDone: widget.onDone,
      );
    }
    final letIn = _in(HostApplicationPile.letIn);
    final notNow = _in(HostApplicationPile.notNow);
    final going = {
      if (!_held.contains(HostApplicationPile.letIn)) ...letIn,
      if (!_held.contains(HostApplicationPile.notNow)) ...notNow,
    };
    final staying = [
      if (widget.toSort > 0) l10n.hostAnswerToSort(count: widget.toSort),
      if (widget.maybe > 0) l10n.hostAnswerMaybe(count: widget.maybe),
    ].join(', ');
    return CatchSheet.standard(
      title: l10n.hostAnswerTitle,
      pinFooter: true,
      footer: CatchButton(
        key: const ValueKey<String>('host-answer-send'),
        label: l10n.hostAnswerSend(count: going.length),
        fullWidth: true,
        onPressed: going.isEmpty ? null : () => widget.onSend(going),
      ),
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchSection(
            title: l10n.hostAnswerGoingOut,
            children: [
              for (final (pile, people, title, body) in [
                (
                  HostApplicationPile.letIn,
                  letIn,
                  l10n.hostAnswerLetIn(count: letIn.length),
                  widget.letInBody ?? l10n.hostAnswerLetInBody,
                ),
                (
                  HostApplicationPile.notNow,
                  notNow,
                  l10n.hostAnswerNotNow(count: notNow.length),
                  widget.notNowBody ?? l10n.hostAnswerNotNowBody,
                ),
              ])
                if (people.isNotEmpty)
                  CatchStack(
                    gap: CatchStackGap.g8,
                    children: [
                      CatchIndexRow(
                        title: title,
                        body: body,
                        onTap: null,
                        end: CatchRowEnd.control(
                          CatchToggleInput(
                            key: ValueKey<String>('host-answer-${pile.name}'),
                            value: !_held.contains(pile),
                            semanticLabel: title,
                            contractExemption:
                                'Which piles this send covers; it is not saved.',
                            onChanged: (on) => setState(
                              () => on ? _held.remove(pile) : _held.add(pile),
                            ),
                          ),
                        ),
                      ),
                      CatchAvatarRow(
                        items: [
                          for (final person in people.values)
                            CatchPersonAvatarItem(name: person.name),
                        ],
                        limit: _faces,
                        countLabelBuilder: (count) => '+$count',
                      ),
                    ],
                  ),
            ],
          ),
          if (staying.isNotEmpty)
            CatchSection(
              title: l10n.hostAnswerStaying,
              children: [
                CatchIndexRow(
                  title: staying,
                  subtitle: l10n.hostAnswerStayingBody,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              ],
            ),
          if (widget.tally case final tally?
              when !_held.contains(HostApplicationPile.letIn))
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchText(
                  l10n.hostAnswerAfter,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
                HostBalanceSection(tally: tally),
              ],
            ),
        ],
      ),
    );
  }
}

/// Sending, and then what was sent and who was not, by why.
class HostAnswerResultSheet extends StatelessWidget {
  const HostAnswerResultSheet({
    super.key,
    required this.answer,
    required this.onDone,
    this.onRetry,
  });

  final HostApplicationAnswerState answer;
  final VoidCallback onDone;

  /// Sends those that did not go through again; null when all did.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final left = answer.left;
    final sent = [
      if (answer.sentTo(HostApplicationPile.letIn) case final people
          when people > 0)
        l10n.hostAnswerDoneIn(count: people),
      if (answer.sentTo(HostApplicationPile.notNow) case final people
          when people > 0)
        l10n.hostAnswerDoneNotNow(count: people),
    ].join(' ');
    return CatchSheet.standard(
      title: answer.sending
          ? l10n.hostAnswerSending
          : left.isEmpty
          ? l10n.hostAnswerDone
          : l10n.hostAnswerDoneExcept(count: left.length),
      subtitle: sent.isEmpty ? null : sent,
      pinFooter: true,
      footer: answer.sending
          ? null
          : CatchStack(
              gap: CatchStackGap.g8,
              children: [
                if (onRetry != null)
                  CatchButton(
                    key: const ValueKey<String>('host-answer-retry'),
                    label: l10n.hostAnswerRetry(count: answer.failed.length),
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: onRetry,
                  ),
                CatchButton(
                  key: const ValueKey<String>('host-answer-done'),
                  label: l10n.hostAnswerClose,
                  fullWidth: true,
                  onPressed: onDone,
                ),
              ],
            ),
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          if (answer.sending)
            CatchMeter(
              value: answer.outcomes.length,
              max: answer.people.length,
              label: l10n.hostAnswerProgress(
                count: answer.outcomes.length,
                total: answer.people.length,
              ),
              showLabel: true,
            ),
          if (left.isNotEmpty)
            CatchSection(
              title: l10n.hostAnswerLeft,
              children: [
                for (final MapEntry(key: person, value: outcome)
                    in left.entries)
                  CatchIndexRow(
                    title: person.name,
                    body: hostAnswerOutcomeText(l10n, outcome),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
