import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/assistance/event_success_compatibility_section.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/widgets/formats_rule_results_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Mixing the teams in board order: the step in the games colour, then the
/// teams with Shuffle again. Showing them to guests is in the screen's dock.
class HostFormatsMixBody extends StatelessWidget {
  const HostFormatsMixBody({
    super.key,
    required this.state,
    required this.onShuffle,
    required this.onRetry,
    this.shuffling = false,
    this.ruleResults = const [],
    this.onEditTables,
    this.tablesError,
  });

  final HostFormatsMixState state;
  final VoidCallback onShuffle;
  final VoidCallback onRetry;
  final bool shuffling;

  /// How each grouping rule turned out in the teams just made.
  final List<String> ruleResults;

  /// Moves guests between teams by hand; null hides Edit teams.
  final VoidCallback? onEditTables;

  /// Why the last shuffle, or reading the teams to edit them, failed.
  final Object? tablesError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsMixState>(
      data: switch (state.status) {
        HostFormatsMixStatus.loading => const CatchData.loading(),
        HostFormatsMixStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsMixFailed,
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
        final teams = state.tables.length;
        final friends = switch (state.friends) {
          EventSuccessArrivalGroupPolicy.keepTogether =>
            l10n.hostFormatsMixFriendsTogether,
          EventSuccessArrivalGroupPolicy.spread =>
            l10n.hostFormatsMixFriendsApart,
          EventSuccessArrivalGroupPolicy.ignore => null,
        };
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
                if (friends case final friends?) CatchText(friends),
              ],
            ),
          ),
          CatchSection(
            title: l10n.hostMatchesGroupsList,
            note: state.tables.isEmpty && !state.waiting
                ? null
                : [
                    if (state.tables.isNotEmpty)
                      l10n.hostMatchesGroupsCount(
                        people: state.seated,
                        teams: teams,
                      ),
                    if (state.waiting) l10n.hostFormatsOnlyYouSee,
                  ].join(' '),
            action: CatchSectionAction(
              label: l10n.hostFormatsShuffleAgain,
              onPressed: shuffling ? null : onShuffle,
            ),
            empty: l10n.hostMatchesGroupsNone,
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
                  value: l10n.hostFormatsPeopleCount(
                    count: table.people.length,
                  ),
                  support: table.people.isEmpty
                      ? null
                      : formatsFirstNames(context, table.people),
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
                  title: l10n.hostMatchesGroupsEdit,
                  icon: CatchIcons.edit,
                  onTap: shuffling ? null : onEditTables,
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

/// What the dock's button does with the teams here, or that it is done.
String hostFormatsShowLabel(AppLocalizations l10n, HostFormatsMixState state) =>
    state.waiting || state.tables.isEmpty
    ? l10n.hostMatchesGroupsShow
    : l10n.hostMatchesGroupsShown;
