import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the host settled on; a null [balance] counts by nothing. A record,
/// so closing the sheet without saving is told apart.
typedef HostBalanceChoice = ({HostApplicationBalance? balance});

/// Which of the form's own questions the team counts people by, and how many
/// they want for each answer.
class HostBalanceSheet extends StatefulWidget {
  const HostBalanceSheet({super.key, required this.questions, this.balance});

  final List<HostBalanceQuestion> questions;
  final HostApplicationBalance? balance;

  @override
  State<HostBalanceSheet> createState() => _HostBalanceSheetState();
}

class _HostBalanceSheetState extends State<HostBalanceSheet> {
  late String? _questionId = widget.balance?.questionId;
  late final Map<String, int> _goals = {...?widget.balance?.goals};

  /// A goal per answer is a short list to fill in, not a hundred steppers.
  static const _mostGoals = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final question = widget.questions
        .where((question) => question.questionId == _questionId)
        .firstOrNull;
    final most = CatchContractConstraints
        .balanceOrganizerApplicationsCallablePayloadBalanceGoalsItemsPeople
        .maximum;
    return CatchSheet.standard(
      title: l10n.hostBalanceSheetTitle,
      subtitle: l10n.hostBalanceSheetHelp,
      footer: CatchButton(
        key: const ValueKey<String>('host-balance-save'),
        label: l10n.hostBalanceSave,
        fullWidth: true,
        onPressed: () => Navigator.of(context).pop<HostBalanceChoice>((
          balance: question == null
              ? null
              : HostApplicationBalance(
                  questionId: question.questionId,
                  goals: {
                    for (final value in question.options.keys)
                      if (_goals[value] case final people? when people > 0)
                        value: people,
                  },
                ),
        )),
      ),
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            align: CatchStackAlign.stretch,
            children: [
              for (final (id, label) in [
                for (final question in widget.questions)
                  (question.questionId, question.label),
                (null, l10n.hostBalanceNone),
              ])
                CatchChoiceTile(
                  key: ValueKey<String>(
                    'host-balance-question-${id ?? 'none'}',
                  ),
                  variant: CatchChoiceTileVariant.row,
                  title: label,
                  selected: id == _questionId,
                  contractExemption:
                      'Saved with the sheet, by its own command.',
                  onTap: () => setState(() => _questionId = id),
                ),
            ],
          ),
          if (question != null && question.options.length <= _mostGoals)
            CatchSection(
              title: l10n.hostBalanceGoals,
              children: [
                for (final MapEntry(key: value, value: label)
                    in question.options.entries)
                  CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g8,
                    align: CatchStackAlign.center,
                    children: [
                      Expanded(child: CatchText(label)),
                      CatchStepper(
                        key: ValueKey<String>('host-balance-goal-$value'),
                        value: _goals[value] ?? 0,
                        min: 0,
                        max: most,
                        valueLabelBuilder: (people) => people == 0
                            ? l10n.hostBalanceNoGoal
                            : '${people.toInt()}',
                        decreaseSemanticLabel: l10n.hostBalanceFewer(
                          answer: label,
                        ),
                        increaseSemanticLabel: l10n.hostBalanceMoreOf(
                          answer: label,
                        ),
                        onChanged: (people) =>
                            setState(() => _goals[value] = people.toInt()),
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
