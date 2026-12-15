import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Your plans in board order: the two-week day strip and its key, the
/// bookings, the saves not booked yet with the way to every save, and the
/// guest's nights out so far. Picking a day narrows both lists to it;
/// picking it again shows everything.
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
    this.selectedDay,
    this.organizerNames = const <String, String>{},
  });

  final YourPlansState state;

  /// The day the lists are narrowed to; null shows every plan.
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<GuestEventCard> onOpenEvent;
  final VoidCallback onAllSaved;
  final Map<String, String> organizerNames;

  @override
  Widget build(BuildContext context) {
    if (state.status == YourPlansStatus.loading) {
      return const CatchPageBody(child: _YourPlansLoading());
    }
    final l10n = context.l10n;
    final day = selectedDay;
    bool onDay(GuestEventCard event) =>
        day == null || _sameDay(event.localStartTime, day);
    final booked = state.booked.where(onDay).toList();
    final saved = state.saved.where(onDay).toList();

    final plans = <Widget>[
      _DayStrip(days: state.days, selectedDay: day, onSelectDay: onSelectDay),
      CatchSection(
        key: const ValueKey<String>('your-plans-booked'),
        title: l10n.dashboardPlansBookedTitle,
        empty: day == null
            ? l10n.dashboardPlansBookedEmpty
            : l10n.dashboardPlansNothingThatDay,
        children: [
          for (final event in booked)
            _PlanRow(
              event: event,
              organizerName: organizerNames[event.organizerId],
              onTap: () => onOpenEvent(event),
            ),
        ],
      ),
      CatchStack(
        gap: CatchStackGap.g12,
        align: CatchStackAlign.start,
        children: [
          CatchSection(
            key: const ValueKey<String>('your-plans-saved'),
            title: l10n.dashboardPlansSavedTitle,
            empty: day == null
                ? l10n.dashboardPlansSavedEmpty
                : l10n.dashboardPlansNothingThatDay,
            children: [
              for (final event in saved)
                _PlanRow(
                  event: event,
                  organizerName: organizerNames[event.organizerId],
                  onTap: () => onOpenEvent(event),
                ),
            ],
          ),
          CatchButton(
            key: const ValueKey<String>('your-plans-all-saved'),
            label: l10n.dashboardPlansAllSaved,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            trailing: CatchIcon(CatchIcons.forward),
            onPressed: onAllSaved,
          ),
        ],
      ),
    ];
    final nightsOut = state.nightsOut;
    final insight = nightsOut == null ? null : _NightsOut(nightsOut);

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

/// The two weeks as two rows of seven equal days, then the key to the
/// marks. A booked day carries a filled mark, a saved one a ring; days
/// gone by cannot be picked.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final List<YourPlansDay> days;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final weekday = DateFormat.E(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final selected = selectedDay;
    return CatchStack(
      key: const ValueKey<String>('your-plans-days'),
      gap: CatchStackGap.g8,
      children: [
        for (var start = 0; start < days.length; start += 7)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g4,
            equal: true,
            children: [
              for (final day in days.skip(start).take(7))
                CatchChoiceTile(
                  key: ValueKey<String>(
                    'your-plans-day-${day.date.month}-${day.date.day}',
                  ),
                  variant: CatchChoiceTileVariant.day,
                  contractExemption:
                      'Narrows Your plans to one day; nothing is saved.',
                  title: '${day.date.day}',
                  subtitle: weekday.format(day.date),
                  meta: day.booked
                      ? l10n.dashboardPlansBookedMark
                      : day.saved
                      ? l10n.dashboardPlansSavedMark
                      : null,
                  selected: selected != null && _sameDay(selected, day.date),
                  onTap: day.past ? null : () => onSelectDay(day.date),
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
  }
}

/// A booked or saved event: the date tile, the title, then the time and
/// the organizer.
class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.event,
    required this.organizerName,
    required this.onTap,
  });

  final GuestEventCard event;
  final String? organizerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final start = event.localStartTime;
    return CatchIndexRow(
      key: ValueKey<String>('your-plans-event-${event.eventId}'),
      date: CatchIndexRowDate(
        day: EventFormatters.shortWeekday(start),
        date: '${start.day}',
        format: catchFormatForActivity(event.activityKind),
      ),
      title: event.title,
      meta: [EventFormatters.time(start), ?organizerName].join(' · '),
      onTap: onTap,
    );
  }
}

/// "14 nights out since July", with the formats the guest went to most.
class _NightsOut extends StatelessWidget {
  const _NightsOut(this.nightsOut);

  final YourPlansNightsOut nightsOut;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final month = DateFormat.MMMM(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(nightsOut.since);
    return CatchSurface(
      key: const ValueKey<String>('your-plans-nights-out'),
      padding: CatchSurfacePadding.sm,
      child: CatchIndexRow(
        icon: CatchIcons.insights,
        title: l10n.dashboardPlansNightsOut(
          count: nightsOut.count,
          month: month,
        ),
        subtitle: [
          for (final format in nightsOut.formats.take(3))
            l10n.dashboardPlansFormatCount(
              format: format.label,
              count: format.count,
            ),
        ].join(' · '),
        titleMaxLines: 2,
        onTap: null,
      ),
    );
  }
}

/// The loading shape: the strip's rows and two plan rows, from the real
/// components.
class _YourPlansLoading extends StatelessWidget {
  const _YourPlansLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.dashboardPlansBookedTitle,
      meta: l10n.dashboardPlansSavedTitle,
      date: const CatchIndexRowDate(day: '', date: ''),
      onTap: null,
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
