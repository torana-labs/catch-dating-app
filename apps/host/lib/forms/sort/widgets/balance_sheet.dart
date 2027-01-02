import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which of the form's own questions the team counts people by, and how many
/// they want for each answer.
class HostBalanceSheet extends StatefulWidget {
  const HostBalanceSheet({
    super.key,
    required this.questions,
    required this.onSave,
    this.balance,
  });

  final List<HostBalanceQuestion> questions;
  final HostApplicationBalance? balance;

  /// Saves what to count by; null counts by nothing. The sheet closes once
  /// that worked.
  final Future<void> Function(HostApplicationBalance? balance) onSave;

  @override
  State<HostBalanceSheet> createState() => _HostBalanceSheetState();
}

class _HostBalanceSheetState extends State<HostBalanceSheet> {
  late String? _questionId = widget.balance?.questionId;
  late final Map<String, int> _goals = {...?widget.balance?.goals};

  bool _saving = false;
  Object? _error;

  Future<void> _save(HostApplicationBalance? balance) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostBalanceSheetState._save:await:widget.onSave watch CAT156 -- The caller's sort controller saves the balance. The sheet holds only what was typed, its busy flag and why the last save failed, all of which end when it closes.
      await widget.onSave(balance);
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  /// A goal per answer is a short list to fill in, not a hundred steppers.
  static const _mostGoals = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final question = widget.questions
        .where((question) => question.questionId == _questionId)
        .firstOrNull;
    // Closed while it saves, the sheet could not say that it failed.
    return PopScope(
      canPop: !_saving,
      child: CatchSheet.sections(
        [
          CatchChoiceField<String>(
            key: const ValueKey<String>('host-balance-question'),
            label: l10n.hostResponseQueryField,
            // No question has an empty id, so it stands for everyone together.
            value: question?.questionId ?? '',
            options: [
              CatchSelectionMenuItem(value: '', label: l10n.hostBalanceNone),
              for (final question in widget.questions)
                CatchSelectionMenuItem(
                  value: question.questionId,
                  label: question.label,
                ),
            ],
            onChanged: (id) => setState(() => _questionId = id),
          ),
          if (question != null && question.options.length <= _mostGoals)
            CatchFormScope(
              limits: _limits,
              child: CatchSection(
                title: l10n.hostBalanceGoals,
                footer: CatchText(
                  l10n.hostBalanceNoGoal,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                children: [
                  for (final MapEntry(key: value, value: label)
                      in question.options.entries)
                    CatchStepperField(
                      key: ValueKey<String>('host-balance-goal-$value'),
                      field: _BalanceField.goal,
                      title: label,
                      value: _goals[value] ?? 0,
                      // No goal is 0; only a goal is saved.
                      min: 0,
                      decreaseSemanticLabel: l10n.hostBalanceFewer(
                        answer: label,
                      ),
                      increaseSemanticLabel: l10n.hostBalanceMoreOf(
                        answer: label,
                      ),
                      onChanged: (people) =>
                          setState(() => _goals[value] = people),
                    ),
                ],
              ),
            ),
        ],
        title: l10n.hostBalanceSheetTitle,
        subtitle: l10n.hostBalanceSheetHelp,
        error: switch (_error) {
          null => null,
          final error => appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.applications,
          ),
        },
        primary: CatchDockAction(
          key: const ValueKey<String>('host-balance-save'),
          label: l10n.hostBalanceSave,
          loading: _saving,
          onPressed: () => _save(
            question == null
                ? null
                : HostApplicationBalance(
                    questionId: question.questionId,
                    goals: {
                      for (final value in question.options.keys)
                        if (_goals[value] case final people? when people > 0)
                          value: people,
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

enum _BalanceField { goal }

final _limits = <Object, CatchFieldLimits>{
  _BalanceField.goal: CatchContractConstraints
      .balanceOrganizerApplicationsCallablePayloadBalanceGoalsItemsPeople
      .limits,
};
