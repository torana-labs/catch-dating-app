import 'package:catch_host_app/live/assistance/event_success_compatibility_section.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/widgets/formats_rule_results_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    this.tablesError,
    this.openersError,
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

  /// Why the last shuffle, or reading the tables to edit them, failed.
  final Object? tablesError;

  /// Why the first-hello switch was not saved.
  final Object? openersError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsMixState>(
      data: switch (state.status) {
        HostFormatsMixStatus.loading => const CatchData.loading(),
        HostFormatsMixStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsErrorTitle,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        ),
        HostFormatsMixStatus.noPlan => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.rules,
            title: l10n.hostFormatsNoPlanTitle,
            message: l10n.hostFormatsNoPlanBody,
          ),
        ),
        HostFormatsMixStatus.running => CatchData.ready(state),
      },
      sample: HostFormatsMixState.sample,
      sectionsBuilder: (state) {
        final startsAt = state.stepStartsAt;
        final tables = state.tables.length;
        return [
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
          CatchSection(
            title: state.forContests
                ? l10n.hostMatchesGroupsList
                : l10n.hostFormatsNewTables,
            note: state.tables.isEmpty && !state.waiting
                ? null
                : [
                    if (state.tables.isNotEmpty)
                      state.forContests
                          ? l10n.hostMatchesGroupsCount(
                              people: state.seated,
                              teams: tables,
                            )
                          : l10n.hostFormatsTablesCount(
                              people: state.seated,
                              tables: tables,
                            ),
                    if (state.waiting) l10n.hostFormatsOnlyYouSee,
                  ].join(' '),
            action: CatchSectionAction(
              label: l10n.hostFormatsShuffleAgain,
              onPressed: shuffling || state.countingDown ? null : onShuffle,
            ),
            empty: state.forContests
                ? l10n.hostMatchesGroupsNone
                : l10n.hostFormatsNewTablesNone,
            children: [
              if (tablesError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              for (final table in state.tables)
                CatchFactRow(
                  key: ValueKey<String>('formats-table-${table.label}'),
                  label: table.label,
                  value: [
                    l10n.hostFormatsPeopleCount(count: table.people.length),
                    if (table.people.isNotEmpty)
                      formatsFirstNames(context, table.people),
                  ].join(' · '),
                ),
            ],
          ),
          if (ruleResults.isNotEmpty)
            HostFormatsRuleResultsSection(results: ruleResults),
          if (onEditTables != null && state.editable.isNotEmpty)
            CatchSection(
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('formats-mix-edit-tables'),
                  title: state.forContests
                      ? l10n.hostMatchesGroupsEdit
                      : l10n.hostFormatsTablesEdit,
                  icon: CatchIcons.edit,
                  onTap: shuffling || state.countingDown ? null : onEditTables,
                ),
              ],
            ),
          if (!state.forContests)
            CatchSection(
              children: [
                if (openersError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                CatchSettingRow(
                  key: const ValueKey<String>('formats-mix-openers'),
                  title: l10n.hostFormatsOpeners,
                  support: l10n.hostFormatsOpenersNote,
                  value: state.openers,
                  contract: CatchContractConstraints
                      .eventSuccessPlanDocumentContextualOpenersEnabled,
                  onChanged: savingOpeners ? null : onOpeners,
                ),
              ],
            ),
          if (state.compatibility && state.plan != null)
            EventSuccessCompatibilitySection(plan: state.plan!),
        ];
      },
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
