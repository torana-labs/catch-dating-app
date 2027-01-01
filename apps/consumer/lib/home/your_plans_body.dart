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
    required this.state,
    required this.onSelectDay,
    required this.onOpenEvent,
    required this.onAllSaved,
    this.onExplore,
    this.selectedDay,
    this.organizerNames = const <String, String>{},
    this.monthView = false,
    this.onMonthViewChanged,
    this.month,
    this.onMonthChanged,
  });

  final YourPlansState state;

  /// The day the lists are narrowed to; null shows every plan.
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<GuestEventCard> onOpenEvent;
  final VoidCallback onAllSaved;

  /// Opens Explore from the empty plans; null leaves the empty state without
  /// a button.
  final VoidCallback? onExplore;
  final Map<String, String> organizerNames;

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
    if (state.status == YourPlansStatus.loading) {
      return const CatchPageBody(child: YourPlansSkeleton());
    }
    final l10n = context.l10n;
    // Nothing booked, saved or gone to: one centred empty state, not an empty
    // calendar over two empty sections.
    if (state.isEmpty) {
      final onExplore = this.onExplore;
      return CatchEmptyState(
        key: const ValueKey<String>('your-plans-empty'),
        icon: CatchIcons.event,
        title: l10n.dashboardPlansEmptyTitle,
        message: l10n.dashboardPlansEmptyBody,
        actions: [
          if (onExplore != null)
            CatchButton(
              key: const ValueKey<String>('your-plans-explore'),
              label: l10n.dashboardHomeFindSomething,
              onPressed: onExplore,
            ),
        ],
      );
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final day = selectedDay;
    bool onDay(GuestEventCard event) =>
        day == null || _sameDay(event.localStartTime, day);
    final today = state.today;
    final lookingBack = day != null && today != null && day.isBefore(today);
    final booked = (lookingBack ? state.history : state.booked)
        .where(onDay)
        .toList();
    final saved = state.saved.where(onDay).toList();

    // The two weeks (or the weeks of the picked day's month) as rows of
    // seven equal days, then the key to the marks. A booked day carries a
    // filled mark, a saved one a ring; days gone by with nothing booked
    // cannot be picked.
    final weekday = DateFormat.E(locale);
    final focus = month ?? day ?? state.next?.localStartTime ?? today;
    final onMonthChanged = this.onMonthChanged;
    final days = monthView && focus != null
        ? state.monthDays(focus)
        : state.days;
    final onMonthViewChanged = this.onMonthViewChanged;
    final dayStrip = CatchStack(
      key: const ValueKey<String>('your-plans-days'),
      gap: CatchStackGap.g8,
      children: [
        if (onMonthViewChanged != null)
          CatchChoiceInput<bool>.segmented(
            key: const ValueKey<String>('your-plans-range'),
            options: [
              CatchOption(value: false, label: l10n.dashboardPlansTwoWeeks),
              CatchOption(value: true, label: l10n.dashboardPlansMonth),
            ],
            selected: monthView,
            contractExemption:
                'Switches what Your plans shows; nothing is saved.',
            onChanged: onMonthViewChanged,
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
                  gap: CatchStackGap.g8,
                  children: [
                    CatchIconAction(
                      key: const ValueKey<String>('your-plans-previous-month'),
                      tooltip: l10n.dashboardPlansPreviousMonth,
                      size: GeneratedCatchSizeTokens.controlMd,
                      onPressed: () =>
                          onMonthChanged(DateTime(focus.year, focus.month - 1)),
                      child: CatchIcon(CatchIcons.back),
                    ),
                    CatchIconAction(
                      key: const ValueKey<String>('your-plans-next-month'),
                      tooltip: l10n.dashboardPlansNextMonth,
                      size: GeneratedCatchSizeTokens.controlMd,
                      onPressed: () =>
                          onMonthChanged(DateTime(focus.year, focus.month + 1)),
                      child: CatchIcon(CatchIcons.forward),
                    ),
                  ],
                ),
            ],
          ),
        for (var start = 0; start < days.length; start += 7)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g4,
            equal: true,
            children: [
              for (final stripDay in days.skip(start).take(7))
                CatchChoiceTile(
                  key: ValueKey<String>(
                    'your-plans-day-${stripDay.date.month}-${stripDay.date.day}',
                  ),
                  variant: CatchChoiceTileVariant.day,
                  contractExemption:
                      'Narrows Your plans to one day; nothing is saved.',
                  title: weekday.format(stripDay.date),
                  subtitle: '${stripDay.date.day}',
                  trailing: stripDay.booked
                      ? const CatchMarker(size: CatchMarkerSize.sm)
                      : stripDay.saved
                      ? const CatchMarker(
                          variant: CatchMarkerVariant.ring,
                          size: CatchMarkerSize.sm,
                        )
                      : null,
                  selected: day != null && _sameDay(day, stripDay.date),
                  onTap: stripDay.past
                      ? null
                      : () => onSelectDay(stripDay.date),
                ),
            ],
          ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g6,
          align: CatchStackAlign.center,
          children: [
            const CatchMarker(size: CatchMarkerSize.sm),
            CatchText(
              l10n.dashboardPlansBookedTitle,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
            const CatchMarker(
              variant: CatchMarkerVariant.ring,
              size: CatchMarkerSize.sm,
            ),
            CatchText(
              l10n.dashboardPlansSavedKey,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
      ],
    );

    // A booked or saved event: the date tile, the title, then the time and
    // the organizer.
    final rows = <List<Widget>>[
      for (final events in [booked, saved])
        [
          for (final event in events)
            CatchIndexRow(
              key: ValueKey<String>('your-plans-event-${event.eventId}'),
              date: CatchIndexRowDate(
                day: EventFormatters.shortWeekday(event.localStartTime),
                date: '${event.localStartTime.day}',
                format: catchFormatForActivity(event.activityKind),
              ),
              title: event.title,
              meta: [
                EventFormatters.time(event.localStartTime),
                ?organizerNames[event.organizerId],
                if (event.isCancelled) l10n.dashboardPlansCancelled,
              ].join(' · '),
              onTap: () => onOpenEvent(event),
              end: const CatchRowEnd.opens(),
            ),
        ],
    ];

    final dayLabel = day == null
        ? null
        : '${EventFormatters.shortWeekday(day)} ${day.day} '
              '${EventFormatters.shortMonth(day)}';
    final plans = <Widget>[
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

    // "14 nights out since July", with the formats the guest went to most and
    // what is still to come. It opens nothing, so it carries no picture.
    final nightsOut = state.nightsOut;
    final Widget? insight = nightsOut == null
        ? null
        : CatchSection(
            key: const ValueKey<String>('your-plans-nights-out'),
            children: [
              CatchIndexRow(
                title: l10n.dashboardPlansNightsOut(
                  count: nightsOut.count,
                  month: DateFormat.MMMM(locale).format(nightsOut.since),
                ),
                subtitle: [
                  for (final format in nightsOut.formats.take(3))
                    l10n.dashboardPlansFormatCount(
                      format: format.label,
                      count: format.count,
                    ),
                ].join(' · '),
                meta: state.bookedCount + state.saved.length == 0
                    ? null
                    : [
                        if (state.bookedCount > 0)
                          l10n.dashboardPlansBookedCount(
                            count: state.bookedCount,
                          ),
                        if (state.saved.isNotEmpty)
                          l10n.youPlansSavedCount(count: state.saved.length),
                      ].join(' · '),
                titleMaxLines: 2,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
            ],
          );

    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            CatchStack(gap: CatchStackGap.g28, children: plans),
            CatchStack(gap: CatchStackGap.g28, children: [?insight]),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [...plans, ?insight],
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Your plans' loading shape: the strip's rows and two plan rows, from the
/// real components.
class YourPlansSkeleton extends StatelessWidget {
  const YourPlansSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.dashboardPlansBookedTitle,
      meta: l10n.dashboardPlansSavedTitle,
      date: const CatchIndexRowDate(day: '', date: ''),
      onTap: null,
      end: const CatchRowEnd.none(),
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(
            title: l10n.dashboardPlansBookedTitle,
            children: [row, row],
          ),
          CatchSection(title: l10n.dashboardPlansSavedTitle, children: [row]),
        ],
      ),
    );
  }
}
