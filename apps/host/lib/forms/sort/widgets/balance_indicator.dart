import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One bar of the count: already in, the In pile and Maybe, against [of]
/// people when there is a number to reach.
class HostBalanceIndicator extends StatelessWidget {
  const HostBalanceIndicator({
    super.key,
    required this.label,
    required this.count,
    this.of,
    this.legend = CatchMeterMode.none,
    this.showLabel = false,
  });

  /// What the bar counts, read aloud and, with [showLabel], over it.
  final String label;
  final HostBalanceCount count;
  final int? of;
  final CatchMeterMode legend;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final of = this.of;
    return CatchMeter(
      variant: CatchMeterVariant.stack,
      legend: legend,
      label: label,
      showLabel: showLabel,
      value: count.coming,
      parts: [
        CatchMeterPart(
          label: l10n.hostBalanceAlreadyIn,
          value: count.alreadyIn,
        ),
        CatchMeterPart(
          label: l10n.hostSortLetIn,
          value: count.letIn,
          color: CatchMeterPartColor.courts,
        ),
        CatchMeterPart(
          label: l10n.hostSortMaybe,
          value: count.maybe,
          color: CatchMeterPartColor.games,
        ),
        if (of != null && of > count.most)
          CatchMeterPart(
            label: l10n.hostBalanceFree,
            value: of - count.most,
            color: CatchMeterPartColor.muted,
          ),
      ],
    );
  }
}
