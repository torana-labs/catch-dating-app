import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The days of Your plans, whole weeks at a time. A booked day carries a
/// filled mark, a saved one a ring; a day gone by with nothing booked cannot
/// be picked. Today says so in place of its weekday.
///
/// Seven days stand in a row. Once large text no longer fits seven, all of
/// them are one strip that scrolls sideways, and it opens at the picked day or
/// at today.
class YourPlansDayGrid extends StatefulWidget {
  const YourPlansDayGrid({
    super.key,
    required this.days,
    required this.onSelectDay,
    this.selectedDay,
    this.today,
  });

  final List<YourPlansDay> days;
  final ValueChanged<DateTime> onSelectDay;
  final DateTime? selectedDay;
  final DateTime? today;

  @override
  State<YourPlansDayGrid> createState() => _YourPlansDayGridState();
}

class _YourPlansDayGridState extends State<YourPlansDayGrid> {
  final _shown = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(YourPlansDayGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another month is another strip; a tap moves nothing.
    if (oldWidget.days.length != widget.days.length ||
        oldWidget.days.firstOrNull?.date != widget.days.firstOrNull?.date) {
      _show();
    }
  }

  /// Brings the day into the strip only; the page stays where it is.
  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final day = _shown.currentContext;
    if (day == null || !day.mounted) return;
    final strip = Scrollable.maybeOf(day, axis: Axis.horizontal);
    final box = day.findRenderObject();
    if (strip == null || box == null) return;
    strip.position.ensureVisible(box, alignment: 0.5);
  });

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final weekday = DateFormat.E(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final focus = widget.selectedDay ?? widget.today;
    final tiles = [
      for (final day in days)
        KeyedSubtree(
          key: _sameDay(day.date, focus) ? _shown : null,
          child: CatchChoiceTile(
            key: ValueKey<String>(
              'your-plans-day-${day.date.month}-${day.date.day}',
            ),
            variant: CatchChoiceTileVariant.day,
            contractExemption:
                'Narrows Your plans to one day; nothing is saved.',
            // At 1.3 to 1.6 times the text the word is wider than a day.
            title:
                _sameDay(day.date, widget.today) &&
                    (textScale <= 1.3 || textScale >= 1.6)
                ? context.l10n.dashboardPlansToday
                : weekday.format(day.date),
            subtitle: '${day.date.day}',
            trailing: day.booked
                ? const CatchMarker(size: CatchMarkerSize.sm)
                : day.saved
                ? const CatchMarker(
                    variant: CatchMarkerVariant.ring,
                    size: CatchMarkerSize.sm,
                  )
                // The mark's room, so a week's days stand level.
                : const SizedBox.square(dimension: CatchSpacing.s2),
            selected: _sameDay(day.date, widget.selectedDay),
            onTap: day.past ? null : () => widget.onSelectDay(day.date),
          ),
        ),
    ];
    if (textScale >= 1.6) {
      return CatchRail(
        label: context.l10n.dashboardPlansDays,
        itemWidth: CatchSpacing.s12 * textScale,
        wrap: CatchRailMode.never,
        children: tiles,
      );
    }
    return CatchStack(
      children: [
        for (var start = 0; start < tiles.length; start += 7)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchSpacing.s1,
            children: [
              for (final tile in tiles.skip(start).take(7))
                Expanded(child: tile),
            ],
          ),
      ],
    );
  }
}

bool _sameDay(DateTime day, DateTime? other) =>
    other != null &&
    day.year == other.year &&
    day.month == other.month &&
    day.day == other.day;
