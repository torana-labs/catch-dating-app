import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

const double _dateMarkerRadius = CatchSpacing.s3;
const double _monthMarkerHeight = CatchSpacing.s10;

enum EventDateTileVariant { weekStrip, monthGrid }

class EventDateTile extends StatelessWidget {
  const EventDateTile({
    super.key,
    required this.date,
    required this.active,
    required this.hasEvent,
    required this.onTap,
    this.layout = EventDateTileVariant.weekStrip,
    this.today = false,
    this.enabled = true,
    this.label,
  });

  final DateTime date;
  final bool active;
  final bool hasEvent;
  final VoidCallback onTap;
  final EventDateTileVariant layout;
  final bool today;
  final bool enabled;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return switch (layout) {
      EventDateTileVariant.weekStrip => WeekDayTile(
        date: date,
        active: active,
        hasEvent: hasEvent,
        onTap: onTap,
        label: label,
      ),
      EventDateTileVariant.monthGrid => MonthDayTile(
        date: date,
        active: active,
        today: today,
        hasEvent: hasEvent,
        enabled: enabled,
        onTap: onTap,
      ),
    };
  }
}

class WeekDayTile extends StatelessWidget {
  const WeekDayTile({
    super.key,
    required this.date,
    required this.active,
    required this.hasEvent,
    required this.onTap,
    this.label,
  });

  final DateTime date;
  final bool active;
  final bool hasEvent;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final day =
        label ?? const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][date.weekday - 1];

    return Semantics(
      button: true,
      selected: active,
      label: context.l10n.eventsEventDateMarkerLabelDayDay2(
        day: day,
        day2: date.day,
      ),
      child: CatchLegacySurface(
        backgroundColor: active ? t.ink : Colors.transparent,
        radius: CatchRadius.none,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(_dateMarkerRadius),
        padding: CatchInsets.contentVerticalCompact,
        onTap: onTap,
        duration: Duration.zero,
        child: Column(
          children: [
            CatchLegacyText(
              day,
              variant: CatchLegacyTextVariant.statusLabel,
              color: active
                  ? t.surface.withValues(alpha: CatchOpacity.scrimFill)
                  : t.ink3,
            ),
            gapH2,
            Text(
              context.l10n.eventsEventDateMarkerTextDay(day: date.day),
              style: CatchTextStyles.statCompact(
                context,
                color: active ? t.surface : t.ink,
              ),
            ),
            gapH4,
            CatchStatusIndicator(
              color: hasEvent ? t.primary : Colors.transparent,
              size: 4,
            ),
          ],
        ),
      ),
    );
  }
}

class MonthDayTile extends StatelessWidget {
  const MonthDayTile({
    super.key,
    required this.date,
    required this.active,
    required this.today,
    required this.hasEvent,
    required this.enabled,
    required this.onTap,
  });

  final DateTime date;
  final bool active;
  final bool today;
  final bool hasEvent;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final textColor = active
        ? t.surface
        : enabled
        ? t.ink
        : t.ink3.withValues(alpha: CatchOpacity.mutedContent);
    final dayText = CatchLegacyText(
      context.l10n.eventsEventDateMarkerTextDay(day: date.day),
      variant: CatchLegacyTextVariant.titleS,
      color: textColor,
    );

    return Semantics(
      button: enabled,
      selected: active,
      label: context.l10n.eventsEventDateMarkerLabelDay(day: date.day),
      child: CatchLegacySurface(
        height: _monthMarkerHeight,
        backgroundColor: active ? t.ink : Colors.transparent,
        radius: CatchRadius.none,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(_dateMarkerRadius),
        borderSpec: (today && !active)
            ? CatchBorderSpec(
                role: CatchBorderRole.boundary,
                color: t.line2,
                width: CatchStroke.hairline,
              )
            : null,
        padding: (today && !active)
            ? const EdgeInsets.all(CatchStroke.hairline)
            : EdgeInsets.zero,
        onTap: enabled ? onTap : null,
        duration: Duration.zero,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            enabled
                ? dayText
                : Visibility(
                    visible: false,
                    maintainState: true,
                    maintainAnimation: true,
                    maintainSize: true,
                    child: dayText,
                  ),
            gapH4,
            CatchStatusIndicator(
              color: hasEvent && enabled ? t.primary : Colors.transparent,
              size: 4,
            ),
          ],
        ),
      ),
    );
  }
}
