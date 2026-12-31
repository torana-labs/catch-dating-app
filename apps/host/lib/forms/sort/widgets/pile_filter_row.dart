import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The four piles with how many are in each; the one listed is chosen.
class HostPileFilterRow extends StatelessWidget {
  const HostPileFilterRow({
    super.key,
    required this.selected,
    required this.count,
    required this.onChanged,
  });

  final HostPileFilter selected;

  /// How many a pile holds; null until they are read.
  final int? Function(HostPileFilter pile) count;
  final ValueChanged<HostPileFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageTabBar<HostPileFilter>.segmented(
      selected: selected,
      size: CatchPageTabBarSize.sm,
      fill: false,
      label: l10n.hostSortPiles,
      options: [
        for (final option in HostPileFilter.values)
          CatchOption(
            value: option,
            label: hostPileFilterText(l10n, option),
            count: count(option),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
