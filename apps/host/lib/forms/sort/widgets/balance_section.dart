import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_indicator.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The running count above the piles: who is in, who would be if every
/// Maybe came, and the same for each answer the team counts by.
class HostBalanceSection extends StatelessWidget {
  const HostBalanceSection({
    super.key,
    required this.tally,
    this.title,
    this.onChoose,
  });

  /// Heads the count where it is not the one of now; null lets the count
  /// head itself.
  final String? title;
  final HostApplicationTally tally;

  /// Opens what to count by; null when the form asks nothing countable.
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final everyone = tally.everyone;
    final places = tally.places;
    final pairs = tally.groups.length == 2;
    final total = places == null
        ? l10n.hostBalanceIn(count: everyone.coming)
        : l10n.hostBalancePlaces(count: everyone.coming, places: places);
    return CatchSection(
      title: title ?? total,
      action: onChoose == null
          ? null
          : CatchSectionAction(
              label: tally.groups.isEmpty
                  ? l10n.hostBalanceChoose
                  : l10n.hostBalanceChange,
              onPressed: onChoose,
            ),
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                if (title != null)
                  CatchText(total, variant: CatchTextVariant.titleRow),
                HostBalanceIndicator(
                  label: l10n.hostSortPiles,
                  count: everyone,
                  of: places,
                  legend: CatchMeterMode.count,
                ),
              ],
            ),
            if (tally.groups.isNotEmpty)
              CatchStack(
                direction: pairs
                    ? CatchStackDirection.row
                    : CatchStackDirection.column,
                gap: CatchStackGap.g16,
                equal: pairs,
                children: [
                  for (final group in tally.groups)
                    CatchStack(
                      gap: CatchStackGap.g8,
                      children: [
                        CatchStack(
                          direction: CatchStackDirection.row,
                          gap: CatchStackGap.g8,
                          children: [
                            Expanded(
                              child: CatchText(
                                group.label ?? l10n.hostBalanceOther,
                                variant: CatchTextVariant.labelAction,
                                maxLines: 1,
                              ),
                            ),
                            CatchText(
                              switch (group.goal) {
                                null => '${group.count.coming}',
                                final goal => l10n.hostBalanceOf(
                                  count: group.count.coming,
                                  goal: goal,
                                ),
                              },
                              variant: CatchTextVariant.labelAction,
                              tone: CatchTextTone.secondary,
                            ),
                          ],
                        ),
                        HostBalanceIndicator(
                          label: group.label ?? l10n.hostBalanceOther,
                          count: group.count,
                          of: group.goal ?? tally.widest,
                        ),
                      ],
                    ),
                ],
              ),
            if (_notes(l10n) case final notes when notes.isNotEmpty)
              CatchText(
                notes.join(' '),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ],
    );
  }

  List<String> _notes(AppLocalizations l10n) => [
    if (tally.booked > tally.everyone.alreadyIn)
      l10n.hostBalanceBooked(count: tally.booked),
    if (tally.noAnswer > 0) l10n.hostBalanceNoAnswer(count: tally.noAnswer),
    if (tally.partOf case final people?) l10n.hostBalanceMore(count: people),
  ];
}
