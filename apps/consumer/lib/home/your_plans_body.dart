import 'package:catch_consumer_app/home/your_plans_day_grid.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Your plans in board order: the two weeks / month switch, the day strip
/// (or the whole month) and its key, the bookings, the saves not booked yet
/// with the way to every save, and the guest's nights out so far with what
/// is planned. Picking a day narrows both lists to it; picking it again
/// shows everything. A day gone by with a booking on it shows that booking.
///
/// Expanded windows put the strip and the lists on the left and the nights
/// out on the right.
class YourPlansBody extends StatelessWidget {
  const YourPlansBody({
    super.key,
    required this.data,
    required this.onSelectDay,
    required this.onOpenEvent,
    required this.onAllSaved,
    this.onExplore,
    this.selectedDay,
    this.monthView = false,
    this.onMonthViewChanged,
    this.month,
    this.onMonthChanged,
  });

  final CatchData<YourPlansState> data;

  /// The day the lists are narrowed to; null shows every plan.
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<GuestEventCard> onOpenEvent;
  final VoidCallback onAllSaved;

  /// Opens Explore from the empty plans; null leaves the empty state without
  /// a button.
  final VoidCallback? onExplore;

  /// Whether the whole month shows in place of the two-week strip.
  final bool monthView;

  /// Switches between the two weeks and the month; null hides the switch.
  final ValueChanged<bool>? onMonthViewChanged;

  /// The month the month view shows; null opens on the picked day's month,
  /// else the next booking's, else this month.
  final DateTime? month;

  /// Steps the month view a month back or on; null hides the arrows.
  final ValueChanged<DateTime>? onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return CatchDataBody<YourPlansState>(
      data: switch (data) {
        // Nothing booked, saved or gone to: one centred empty state, not an
        // empty calendar over two empty sections.
        CatchDataReady(:final value) when value.isEmpty => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('your-plans-empty'),
            icon: CatchIcons.event,
            title: l10n.dashboardPlansEmptyTitle,
            message: l10n.dashboardPlansEmptyBody,
            actions: [
              if (onExplore case final onExplore?)
                CatchButton(
                  key: const ValueKey<String>('your-plans-explore'),
                  label: l10n.sharedActionFindEvents,
                  onPressed: onExplore,
                ),
            ],
          ),
        ),
        final data => data,
      },
      sample: YourPlansState.sample,
      sectionsBuilder: (state) {
        final day = selectedDay;
        bool onDay(GuestEventCard event) =>
            day == null || _sameDay(event.localStartTime, day);
        final today = state.today;
        // A picked day shows what is over on it too, as today can have both.
        final booked = [
          if (day != null) ...state.history.reversed.where(onDay),
          ...state.booked.where(onDay),
        ];
        final saved = state.saved.where(onDay).toList();

        // The two weeks (or the weeks of the picked day's month) as rows of
        // seven equal days, then the key to the marks. A booked day carries a
        // filled mark, a saved one a ring; days gone by with nothing booked
        // cannot be picked.
        final focus = month ?? day ?? state.next?.localStartTime ?? today;
        final onMonthChanged = this.onMonthChanged;
        final days = monthView && focus != null
            ? state.monthDays(focus)
            : state.days;
        final onMonthViewChanged = this.onMonthViewChanged;
        final dayStrip = CatchStack(
          key: const ValueKey<String>('your-plans-days'),
          children: [
            if (onMonthViewChanged != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CatchPageTabBar<bool>.segmented(
                  key: const ValueKey<String>('your-plans-range'),
                  options: [
                    CatchOption(
                      value: false,
                      label: l10n.dashboardPlansTwoWeeks,
                    ),
                    CatchOption(value: true, label: l10n.dashboardPlansMonth),
                  ],
                  selected: monthView,
                  onChanged: onMonthViewChanged,
                  // Beside a wide page it is as wide as its words.
                  fill:
                      CatchRootScope.sizeClassOf(context) ==
                      CatchWindowSize.compact,
                ),
              ),
            if (monthView && focus != null)
              CatchStack(
                direction: CatchStackDirection.row,
                justify: CatchStackJustify.between,
                align: CatchStackAlign.center,
                children: [
                  Flexible(
                    child: CatchText(
                      DateFormat.yMMMM(locale).format(focus),
                      key: const ValueKey<String>('your-plans-month'),
                      variant: CatchTextVariant.titleRow,
                    ),
                  ),
                  if (onMonthChanged != null)
                    CatchStack(
                      direction: CatchStackDirection.row,
                      children: [
                        CatchIconAction(
                          key: const ValueKey<String>(
                            'your-plans-previous-month',
                          ),
                          tooltip: l10n.dashboardPlansPreviousMonth,
                          size: GeneratedCatchSizeTokens.controlMd,
                          onPressed: () => onMonthChanged(
                            DateTime(focus.year, focus.month - 1),
                          ),
                          child: CatchIcon(CatchIcons.previous),
                        ),
                        CatchIconAction(
                          key: const ValueKey<String>('your-plans-next-month'),
                          tooltip: l10n.dashboardPlansNextMonth,
                          size: GeneratedCatchSizeTokens.controlMd,
                          onPressed: () => onMonthChanged(
                            DateTime(focus.year, focus.month + 1),
                          ),
                          child: CatchIcon(CatchIcons.next),
                        ),
                      ],
                    ),
                ],
              ),
            YourPlansDayGrid(
              days: days,
              selectedDay: day,
              today: today,
              onSelectDay: onSelectDay,
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              children: [
                for (final (variant, label) in [
                  (CatchMarkerVariant.dot, l10n.dashboardPlansBookedTitle),
                  (CatchMarkerVariant.ring, l10n.dashboardPlansSavedKey),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.micro6,
                    children: [
                      CatchMarker(variant: variant, size: CatchMarkerSize.sm),
                      CatchText(
                        label,
                        variant: CatchTextVariant.bodyMeta,
                        tone: CatchTextTone.secondary,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        );

        // A booked or saved event: the date tile, the title, then the time and
        // the place.
        final rows = <List<Widget>>[
          for (final events in [booked, saved])
            [
              for (final event in events)
                CatchEventRow(
                  key: ValueKey<String>('your-plans-event-${event.eventId}'),
                  date: CatchIndexRowDate(
                    day: EventFormatters.shortWeekday(event.localStartTime),
                    date: '${event.localStartTime.day}',
                    format: catchFormatForActivity(event.activityKind),
                  ),
                  title: event.title,
                  support: [
                    EventFormatters.time(event.localStartTime),
                    if (event.locationName.isNotEmpty) event.locationName,
                  ].join(' · '),
                  status: event.isCancelled
                      ? l10n.dashboardPlansCancelled
                      : null,
                  statusTone: CatchIndexRowTone.danger,
                  onTap: () => onOpenEvent(event),
                ),
            ],
        ];

        final dayLabel = day == null
            ? null
            : '${EventFormatters.shortWeekday(day)} ${day.day} '
                  '${EventFormatters.shortMonth(day)}';
        return [
          dayStrip,
          CatchSection(
            key: const ValueKey<String>('your-plans-booked'),
            // With a day picked the first list says which.
            title: [l10n.dashboardPlansBookedTitle, ?dayLabel].join(' · '),
            empty: day == null
                ? l10n.dashboardPlansBookedEmpty
                : l10n.dashboardPlansNothingThatDay,
            children: rows[0],
          ),
          // "All saved" is the section's own link, beside its title, and only
          // when there is something saved to see.
          CatchSection(
            key: const ValueKey<String>('your-plans-saved'),
            title: l10n.dashboardPlansSavedTitle,
            action: state.saved.isEmpty
                ? null
                : CatchSectionAction.opens(
                    label: l10n.dashboardPlansAllSaved,
                    onPressed: onAllSaved,
                  ),
            empty: day == null
                ? l10n.dashboardPlansSavedEmpty
                : l10n.dashboardPlansNothingThatDay,
            children: rows[1],
          ),
        ];
      },
      // "14 events since July", with the formats the guest went to most and
      // what is still to come. It opens nothing, so it carries no picture.
      asideBuilder: (state) {
        final nightsOut = state.nightsOut;
        return [
          if (nightsOut != null)
            CatchSection(
              key: const ValueKey<String>('your-plans-nights-out'),
              children: [
                CatchFactRow(
                  label: l10n.dashboardPlansNightsOut(
                    count: nightsOut.count,
                    month: DateFormat.MMMM(locale).format(nightsOut.since),
                  ),
                  value: [
                    for (final line in [
                      [
                        for (final format in nightsOut.formats.take(3))
                          l10n.dashboardPlansFormatCount(
                            format: format.label,
                            count: format.count,
                          ),
                      ],
                      [
                        if (state.bookedCount > 0)
                          l10n.dashboardPlansBookedCount(
                            count: state.bookedCount,
                          ),
                        if (state.saved.isNotEmpty)
                          l10n.youPlansSavedCount(count: state.saved.length),
                      ],
                    ])
                      if (line.isNotEmpty) line.join(' · '),
                  ].join('\n'),
                ),
              ],
            ),
        ];
      },
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
