import 'package:catch_host_app/live/assistance/event_success_compatibility_section.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/widgets/formats_rule_results_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_table_row.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Mixing the teams in board order: the step in the games colour, who is
/// seated, the new tables with Shuffle again, and the first-hello switch.
/// The reveal lives in the screen's dock.
///
/// Not drawn, because nothing stores it: "Keep the team names" (scores stay
/// with the table either way).
class HostFormatsMixBody extends StatelessWidget {
  const HostFormatsMixBody({
    super.key,
    required this.state,
    required this.onShuffle,
    required this.onOpeners,
    required this.onRetry,
    this.shuffling = false,
    this.savingOpeners = false,
    this.ruleResults = const [],
    this.onEditTables,
  });

  final HostFormatsMixState state;
  final VoidCallback onShuffle;
  final ValueChanged<bool> onOpeners;
  final VoidCallback onRetry;
  final bool shuffling;
  final bool savingOpeners;

  /// How each grouping rule turned out in the tables just made.
  final List<String> ruleResults;

  /// Moves guests between tables by hand; null hides Edit groups.
  final VoidCallback? onEditTables;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostFormatsMixStatus.loading:
        return const CatchPageBody(child: CatchLoadingIndicator());
      case HostFormatsMixStatus.error:
        return CatchPageBody(
          child: CatchErrorState(
            title: l10n.hostFormatsErrorTitle,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        );
      case HostFormatsMixStatus.noPlan:
        return CatchPageBody(
          child: CatchEmptyState(
            icon: CatchIcons.rules,
            title: l10n.hostFormatsNoPlanTitle,
            message: l10n.hostFormatsNoPlanBody,
          ),
        );
      case HostFormatsMixStatus.running:
        break;
    }
    final startsAt = state.stepStartsAt;
    final tables = state.tables.length;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: CatchSurfaceColor.games,
          child: CatchStack(
            children: [
              CatchText(switch (startsAt) {
                _ when state.forContests => l10n.hostMatchesGroupsKicker,
                final startsAt? when state.steps > 0 =>
                  l10n.hostFormatsMixKicker(
                    index: state.stepIndex + 1,
                    total: state.steps,
                    time: AppTimeFormatters.time(startsAt),
                  ),
                _ => l10n.hostFormatsMixKickerPlain,
              }, variant: CatchTextVariant.labelKicker),
              CatchText(
                state.forContests
                    ? l10n.hostMatchesGroupsTitle
                    : l10n.hostFormatsMixTitle,
                variant: CatchTextVariant.displayLg,
              ),
              CatchText(
                state.forContests
                    ? l10n.hostMatchesGroupsBody
                    : l10n.hostFormatsMixBody,
              ),
            ],
          ),
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          minShare: 96,
          children: [
            CatchMetricTile.stat(
              label: state.forContests
                  ? l10n.hostMatchesGroupsStatPeople
                  : l10n.hostFormatsStatSeated,
              value: '${state.seated}',
            ),
            CatchMetricTile.stat(
              label: state.forContests
                  ? l10n.hostMatchesGroupsStat
                  : l10n.hostFormatsStatTables,
              value: '$tables',
            ),
            CatchMetricTile.stat(
              label: state.forContests
                  ? l10n.hostMatchesGroupsStatEach
                  : l10n.hostFormatsStatPerTable,
              value: tables == 0
                  ? '0'
                  : (state.seated / tables).toStringAsFixed(1),
            ),
          ],
        ),
        CatchSection(
          title: state.forContests
              ? l10n.hostMatchesGroupsList
              : l10n.hostFormatsNewTables,
          note: state.waiting ? l10n.hostFormatsOnlyYouSee : null,
          action: CatchSectionAction(
            label: l10n.hostFormatsShuffleAgain,
            onPressed: shuffling || state.countingDown ? null : onShuffle,
          ),
          empty: state.forContests
              ? l10n.hostMatchesGroupsNone
              : l10n.hostFormatsNewTablesNone,
          children: [
            for (final table in state.tables)
              FormatsTableRow(
                key: ValueKey<String>('formats-table-${table.label}'),
                label: table.label,
                people: table.people,
              ),
          ],
        ),
        if (ruleResults.isNotEmpty)
          HostFormatsRuleResultsSection(results: ruleResults),
        if (onEditTables != null && state.editable.isNotEmpty)
          CatchButton(
            key: const ValueKey<String>('formats-mix-edit-tables'),
            label: l10n.eventSuccessEventSuccessHostOverridesLabelEditGroups,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.edit),
            fullWidth: true,
            onPressed: shuffling || state.countingDown ? null : onEditTables,
          ),
        if (!state.forContests)
          CatchSection(
            children: [
              CatchIndexRow(
                title: l10n.hostFormatsOpeners,
                subtitle: l10n.hostFormatsOpenersNote,
                onTap: null,
                density: CatchIndexRowSize.roomy,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('formats-mix-openers'),
                    value: state.openers,
                    semanticLabel: l10n.hostFormatsOpeners,
                    contract: CatchContractConstraints
                        .eventSuccessPlanDocumentContextualOpenersEnabled,
                    onChanged: savingOpeners ? null : onOpeners,
                  ),
                ),
              ),
            ],
          ),
        if (state.compatibility && state.plan != null)
          EventSuccessCompatibilitySection(plan: state.plan!),
      ],
    );
  }
}

/// What the dock's button does with the groups here, or that it is done.
String hostFormatsShowLabel(AppLocalizations l10n, HostFormatsMixState state) {
  if (!state.canShow && state.tables.isNotEmpty) {
    return state.forContests
        ? l10n.hostMatchesGroupsShown
        : l10n.hostFormatsRevealDone;
  }
  if (state.forContests) return l10n.hostMatchesGroupsShow;
  return state.countsDown && state.countdownSeconds > 0
      ? l10n.hostFormatsReveal(seconds: state.countdownSeconds)
      : l10n.hostFormatsRevealNow;
}
