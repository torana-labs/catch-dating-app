import 'package:catch_host_app/live/formats/formats_rules_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_rule_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Grouping in board order: the answers that shape the groups (each saved
/// rule, with Add), and the consent notice.
///
/// Not drawn, because nothing stores or computes them: "The aim" (meet new
/// people, balanced groups, like with like) and the "With these rules"
/// preview stats.
class HostFormatsRulesBody extends StatelessWidget {
  const HostFormatsRulesBody({
    super.key,
    required this.state,
    required this.onAdd,
    required this.onAddQuestion,
    required this.onOpen,
    required this.onRetry,
  });

  final HostFormatsRulesState state;
  final VoidCallback onAdd;

  /// Opens the booking form, when it asks nothing a rule can use.
  final VoidCallback onAddQuestion;
  final ValueChanged<HostFormatsRule> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostFormatsRulesStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      case HostFormatsRulesStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? StateError('The rules could not be read.'),
            title: l10n.loadFailedTheGroupRules,
            context: AppErrorContext.event,
            onRetry: onRetry,
          ),
        );
      case HostFormatsRulesStatus.ready:
        break;
    }
    return CatchPageBody.screen(
      children: [
        CatchSection(
          title: l10n.hostFormatsRulesAnswers,
          action: state.canAdd
              ? CatchSectionAction(label: l10n.hostFormatsAdd, onPressed: onAdd)
              : null,
          whenEmpty: state.canAdd
              ? CatchEmptyReason.firstUse(
                  title: l10n.emptyGroupRulesTitle,
                  action: CatchEmptyAction(
                    label: l10n.emptyGroupRulesAction,
                    onPressed: onAdd,
                  ),
                )
              : CatchEmptyReason.needsFirst(
                  title: l10n.emptyGroupRulesNothingToUseTitle,
                  action: CatchEmptyAction(
                    label: l10n.hostFormAddQuestion,
                    onPressed: onAddQuestion,
                  ),
                ),
          children: [
            for (final rule in state.rules)
              FormatsRuleRow(
                key: ValueKey<String>('formats-rule-${rule.rule.featureId}'),
                rule: rule.rule,
                question: rule.question,
                formTitle: rule.formTitle,
                coverage: rule.coverage,
                rosterCount: state.rosterCount,
                onTap: () => onOpen(rule),
              ),
          ],
        ),
        CatchNotice.inline(
          title: l10n.hostFormatsConsentTitle,
          body: l10n.hostFormatsConsentBody,
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.protected,
        ),
      ],
    );
  }
}
