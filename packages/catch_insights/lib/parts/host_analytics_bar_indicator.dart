import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One period of a host report series: when it starts, its count, and
/// whether it is still running.
@immutable
class HostAnalyticsBar {
  const HostAnalyticsBar({
    required this.periodStart,
    required this.value,
    this.partial = false,
  });

  final DateTime periodStart;
  final num value;

  /// The period has not ended yet, so its count is still growing.
  final bool partial;

  @override
  bool operator ==(Object other) =>
      other is HostAnalyticsBar &&
      other.periodStart == periodStart &&
      other.value == value &&
      other.partial == partial;

  @override
  int get hashCode => Object.hash(periodStart, value, partial);
}

/// A report series as the system bar chart: each period labelled by its
/// start ("29 Sep", or the weekday when [daily]), the running period
/// outlined, and [label] read aloud.
class HostAnalyticsBarIndicator extends StatelessWidget {
  const HostAnalyticsBarIndicator({
    super.key,
    required this.bars,
    required this.label,
    this.daily = false,
  });

  final List<HostAnalyticsBar> bars;
  final String label;
  final bool daily;

  @override
  Widget build(BuildContext context) {
    final dateOf = daily
        ? AppTimeFormatters.shortWeekday
        : AppTimeFormatters.monthDay;
    return CatchBarIndicator.chart(
      label: label,
      bars: [
        for (final bar in bars)
          CatchBarIndicatorBar(
            label: dateOf(bar.periodStart),
            value: bar.value < 0 ? 0 : bar.value,
            partial: bar.partial,
          ),
      ],
    );
  }
}
