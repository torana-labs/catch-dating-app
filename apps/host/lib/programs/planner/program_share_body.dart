import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The counts-only view for the family: View only, when it was counted, guests
/// and households, who is coming to each function, heads and food needs for
/// the caterer, the replies still to come, and the hotels. No names, and no
/// section with nothing in it.
class HostProgramShareBody extends StatelessWidget {
  const HostProgramShareBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final HostProgramShareState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostProgramShareState>(
      data: switch (state.status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready when state.counts?.guestCount == 0 =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.people,
              title: l10n.programsGuestsEmptyTitle,
              message: l10n.hostProgramShareEmptyBody,
            ),
          ),
        HostProgramStatus.ready => CatchData.ready(state),
        _ => const CatchData.loading(),
      },
      sample: hostProgramShareSample,
      sectionsBuilder: (state) {
        final counts = state.counts!;
        final functions = counts.functions;
        final waiting = functions.where((f) => f.rsvpPending > 0).toList();
        return [
          // A manager opens their own program, so nobody shared it with them.
          if (state.access?.isManager == false)
            CatchStack(
              direction: CatchStackDirection.row,
              justify: CatchStackJustify.between,
              align: CatchStackAlign.center,
              children: [
                CatchText(
                  l10n.hostProgramShareKicker,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
                CatchBadge(label: l10n.hostProgramShareViewOnly),
              ],
            ),
          CatchText(
            l10n.hostProgramShareUpdated(
              time: AppTimeFormatters.time(counts.serverTime),
            ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchMetricSection(
            children: [
              CatchMetricTile.stat(
                label: l10n.hostProgramStatGuests,
                value: '${counts.guestCount}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramStatHouseholds,
                value: '${counts.householdCount}',
              ),
            ],
          ),
          if (functions.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramShareComing,
              footer: waiting.isEmpty
                  ? CatchText(
                      l10n.hostProgramShareAllReplied,
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                    )
                  : null,
              children: [
                for (final function in functions)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-share-${function.functionId}',
                    ),
                    title: state.functionName(function.functionId),
                    subtitle: [
                      l10n.hostProgramShareComingLine(
                        coming: function.rsvpAttending,
                        invited: function.invitedCount,
                      ),
                      if (function.rsvpMaybe > 0)
                        l10n.hostProgramShareMaybe(count: function.rsvpMaybe),
                    ].join(' · '),
                    progress: function.invitedCount == 0
                        ? null
                        : CatchIndexRowProgress(
                            value: function.rsvpAttending,
                            max: function.invitedCount,
                            label: state.functionName(function.functionId),
                          ),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
          if (functions.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramShareCaterer,
              note: l10n.hostProgramShareCatererNote,
              children: [
                for (final function in functions)
                  CatchFactRow(
                    label: state.functionName(function.functionId),
                    value: l10n.hostProgramPeople(
                      count: function.expectedHeads,
                    ),
                  ),
              ],
            ),
          if (counts.foodNeeds.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramShareFoodNeeds,
              children: [
                for (final row in counts.foodNeeds)
                  CatchFactRow(
                    key: ValueKey<String>(
                      'host-programme-share-food-${row.need.name}',
                    ),
                    label: _foodNeedLabel(l10n, row.need),
                    value: l10n.hostProgramPeople(count: row.guests),
                  ),
              ],
            ),
          if (waiting.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramShareWaiting,
              children: [
                for (final function in waiting)
                  CatchFactRow(
                    key: ValueKey<String>(
                      'host-programme-share-waiting-${function.functionId}',
                    ),
                    label: state.functionName(function.functionId),
                    value: l10n.hostProgramPeople(count: function.rsvpPending),
                  ),
              ],
            ),
          if (counts.hotels.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramTravelHotels,
              children: [
                for (final hotel in counts.hotels)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-share-hotel-${hotel.hotelId}',
                    ),
                    icon: CatchIcons.hotel,
                    title: state.hotelName(hotel.hotelId),
                    subtitle: l10n.hostProgramShareArrived(
                      arrived: hotel.arrivedGuestCount,
                      total: hotel.routedGuestCount,
                    ),
                    end: const CatchRowEnd.none(),
                    onTap: null,
                  ),
              ],
            ),
        ];
      },
    );
  }
}

String _foodNeedLabel(AppLocalizations l10n, ProgramFoodNeed need) =>
    switch (need) {
      ProgramFoodNeed.vegetarian => l10n.hostProgramFoodVegetarian,
      ProgramFoodNeed.jain => l10n.hostProgramFoodJain,
      ProgramFoodNeed.vegan => l10n.hostProgramFoodVegan,
      ProgramFoodNeed.halal => l10n.hostProgramFoodHalal,
      ProgramFoodNeed.glutenFree => l10n.hostProgramFoodGlutenFree,
      ProgramFoodNeed.nutAllergy => l10n.hostProgramFoodNutAllergy,
    };
