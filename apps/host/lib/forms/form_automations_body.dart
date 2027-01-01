import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automation_labels.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One form's automations in reading order: what they cover, the rules
/// (each opens its editor), the two quick presets, then the run history
/// with each run's outcome.
class HostFormAutomationsBody extends StatelessWidget {
  const HostFormAutomationsBody({
    super.key,
    required this.formId,
    required this.state,
    required this.sources,
    required this.onEdit,
    required this.onPreset,
    required this.onLoadMore,
  });

  /// The form the rules are for; null lists every rule.
  final String? formId;

  /// The rules and runs; null while they are read.
  final HostFormAutomationsState? state;

  /// The organizer's forms, tags and events, for names; null while read.
  final HostSavedAudienceFilterOptions? sources;
  final ValueChanged<HostFormAutomationRule> onEdit;

  /// Creates a preset rule with this step.
  final ValueChanged<HostFormAutomationActionKind> onPreset;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormAutomationsState>(
      data: switch (state) {
        null => const CatchData.loading(),
        final state => CatchData.ready(state),
      },
      sample: hostFormAutomationsSample,
      sectionsBuilder: (state) {
        // A starter goes once a rule does the same when someone answers.
        final presets = [
          if (formId != null)
            for (final kind in const [
              HostFormAutomationActionKind.notifyTeam,
              HostFormAutomationActionKind.createCrmContact,
            ])
              if (!state.rules.any(
                (rule) =>
                    rule.trigger ==
                        HostFormAutomationTrigger.responseSubmitted &&
                    rule.condition == null &&
                    rule.actions.any((action) => action.kind == kind),
              ))
                kind,
        ];
        return [
          if (formId == null)
            CatchText(
              l10n.hostAudienceAutomationScopeAll,
              tone: CatchTextTone.secondary,
            ),
          if (state.rules.isEmpty)
            CatchEmptyState(
              icon: CatchIcons.magic,
              title: l10n.hostFormAutomationsEmptyTitle,
              message: l10n.hostFormAutomationsEmptyBody,
            )
          else
            CatchSection(
              title: l10n.hostFormAutomationsRules,
              children: [
                for (final rule in state.rules)
                  CatchLinkRow(
                    key: ValueKey<String>('automation-edit-${rule.ruleId}'),
                    title: rule.name,
                    support: [
                      if (formId == null && rule.formId != null)
                        sources?.forms
                                .where((form) => form.id == rule.formId)
                                .firstOrNull
                                ?.title ??
                            l10n.hostAudienceThisForm,
                      hostFormAutomationRuleSummary(l10n, rule, sources),
                    ].join('\n'),
                    value: rule.enabled
                        ? null
                        : l10n.hostAudienceAutomationPaused,
                    onTap: () => onEdit(rule),
                  ),
              ],
            ),
          if (presets.isNotEmpty)
            CatchSection(
              title: l10n.hostAudienceAutomationShortcuts,
              children: [
                for (final kind in presets) ...[
                  if (state.presetFailure case (
                    final error,
                    kind: final failed,
                  ) when failed == kind)
                    CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.forms,
                    ),
                  CatchTaskRow.action(
                    title: hostFormAutomationActionText(l10n, kind),
                    action: CatchRowEndAction(
                      key: ValueKey<String>('automation-preset-${kind.name}'),
                      label: l10n.hostPeopleAdd,
                      semanticLabel: hostFormAutomationActionText(l10n, kind),
                      onPressed: state.adding != null
                          ? null
                          : () => onPreset(kind),
                    ),
                  ),
                ],
              ],
            ),
          if (state.runs.isNotEmpty)
            CatchSection(
              title: l10n.hostFormAutomationsRuns,
              more: state.hasMore
                  ? CatchSectionMore(
                      key: const ValueKey<String>('automation-runs-more'),
                      label: state.moreFailed
                          ? l10n.sharedActionTryAgain
                          : l10n.hostPeopleShowMore,
                      status: state.loadingMore
                          ? CatchButtonStatus.loading
                          : CatchButtonStatus.idle,
                      error: state.moreFailed
                          ? l10n.hostFormsLoadMoreFailed
                          : null,
                      onPressed: onLoadMore,
                    )
                  : null,
              footer: CatchText(
                l10n.hostAutomationRunHelp,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              children: [
                for (final run in state.runs)
                  CatchFactRow(
                    key: ValueKey<String>('automation-run-${run.runId}'),
                    label:
                        state.rules
                            .where((rule) => rule.ruleId == run.ruleId)
                            .firstOrNull
                            ?.name ??
                        run.ruleName ??
                        l10n.hostFormAutomationsTitle,
                    value:
                        '${hostFormAutomationRunStatusText(l10n, run.status)} · '
                        '${AppTimeFormatters.compactRelativeTime(run.createdAt)}\n'
                        '${hostFormAutomationRunBody(l10n, run)}',
                  ),
              ],
            ),
        ];
      },
    );
  }
}
