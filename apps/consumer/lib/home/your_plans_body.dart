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
    required this.onExplore,
    this.onRetryNightsOut,
    this.nearby = const <Widget>[],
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

  /// Opens Explore, where there is something to book or save.
  final VoidCallback onExplore;

  /// Reads the nights out again after they could not be read.
  final VoidCallback? onRetryNightsOut;

  /// Real events under the message when there are no plans at all.
  final List<Widget> nearby;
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
    // How many nights out there were is a line of its own; when it could not
    // be read, that line says so.
    final nightsOutFailed = state.nightsOutFailed
        ? CatchSection.failed(
            key: const ValueKey<String>('your-plans-nights-out-failed'),
            message: l10n.loadFailedPastEvents,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryNightsOut,
          )
        : null;
    // Nothing booked, saved or gone to: one message, not an empty calendar
    // over two empty sections.
    if (state.isEmpty) {
      return CatchPageBody(
        child: CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.dashboardPlansEmptyTitle,
            message: l10n.emptyYourPlansBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('your-plans-explore'),
              label: l10n.dashboardHomeFindSomething,
              onPressed: onExplore,
            ),
          ),
          key: const ValueKey<String>('your-plans-empty'),
          icon: CatchIcons.event,
          next: [?nightsOutFailed, ...nearby],
        ),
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

    final plans = <Widget>[
      dayStrip,
      CatchSection(
        key: const ValueKey<String>('your-plans-booked'),
        title: l10n.dashboardPlansBookedTitle,
        whenEmpty: day == null
            ? CatchEmptyReason.firstUse(
                title: l10n.dashboardPlansBookedEmpty,
                action: CatchEmptyAction(
                  label: l10n.emptyYourPlansBookedAction,
                  onPressed: onExplore,
                ),
              )
            : CatchEmptyReason.noMatch(
                title: l10n.emptyYourPlansBookedOneDayPickedTitle,
                clear: CatchEmptyAction(
                  key: const ValueKey<String>('your-plans-show-all'),
                  label: l10n.exploreExploreMapScreenActionShowAll,
                  onPressed: () => onSelectDay(day),
                ),
              ),
        children: rows[0],
      ),
      // "All saved" is the section's own link, beside its title, and only
      // when there is something saved to see. With a day picked, or nothing
      // booked either, Booked already says there is nothing.
      if (saved.isNotEmpty || (day == null && state.booked.isNotEmpty))
        CatchSection(
          key: const ValueKey<String>('your-plans-saved'),
          title: l10n.dashboardPlansSavedTitle,
          action: state.saved.isEmpty
              ? null
              : CatchSectionAction.opens(
                  label: l10n.dashboardPlansAllSaved,
                  onPressed: onAllSaved,
                ),
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyYourPlansSavedTitle,
            action: CatchEmptyAction(
              label: l10n.emptyYourPlansBookedAction,
              onPressed: onExplore,
            ),
          ),
          children: rows[1],
        ),
    ];

    // "14 nights out since July", with the formats the guest went to most,
    // then what is planned: how many, the kilometres of any runs, and when
    // the next booking starts. Without nights out the plans lead.
    final nightsOut = state.nightsOut;
    final next = state.next;
    final planned = [
      if (state.planned > 0) l10n.dashboardPlansPlanned(count: state.planned),
      if (state.runKm > 0)
        l10n.dashboardPlansRunKm(
          distance: EventFormatters.distanceKm(state.runKm),
        ),
      if (next != null)
        l10n.dashboardPlansNext(
          when:
              '${EventFormatters.shortWeekday(next.localStartTime)} '
              '${EventFormatters.time(next.localStartTime)}',
        ),
    ].join(' · ');
    final Widget? insight = nightsOut == null && planned.isEmpty
        ? null
        : CatchSurface(
            key: const ValueKey<String>('your-plans-nights-out'),
            padding: CatchSurfacePadding.sm,
            child: CatchIndexRow(
              icon: CatchIcons.insights,
              title: nightsOut == null
                  ? planned
                  : l10n.dashboardPlansNightsOut(
                      count: nightsOut.count,
                      month: DateFormat.MMMM(locale).format(nightsOut.since),
                    ),
              subtitle: nightsOut == null
                  ? null
                  : [
                      for (final format in nightsOut.formats.take(3))
                        l10n.dashboardPlansFormatCount(
                          format: format.label,
                          count: format.count,
                        ),
                    ].join(' · '),
              meta: nightsOut == null || planned.isEmpty ? null : planned,
              titleMaxLines: 2,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
          );

    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            CatchStack(gap: CatchStackGap.g28, children: plans),
            CatchStack(
              gap: CatchStackGap.g28,
              children: [?insight, ?nightsOutFailed],
            ),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [...plans, ?insight, ?nightsOutFailed],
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
