import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pick several and Pick all above a list, with the list's own buttons after
/// them. Picking needs more than one person to pick from.
class HostPickSeveralRow extends StatelessWidget {
  const HostPickSeveralRow({
    super.key,
    required this.picked,
    required this.total,
    this.onPicking,
    this.onPickAll,
    this.children = const <Widget>[],
  });

  /// How many are picked; null while not picking.
  final int? picked;

  /// How many could be.
  final int total;

  /// Starts and stops picking.
  final VoidCallback? onPicking;
  final VoidCallback? onPickAll;

  /// The list's own tools.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = this.picked;
    return CatchToolRow(
      children: [
        if (onPicking != null && (total > 1 || picked != null))
          CatchToolButton(
            key: const ValueKey<String>('host-sort-pick'),
            label: picked == null
                ? l10n.hostSortPickSeveral
                : l10n.hostSortPickDone,
            icon: picked == null ? CatchIcons.checklist : CatchIcons.close,
            onPressed: onPicking,
          ),
        if (picked != null && onPickAll != null)
          CatchToolButton(
            key: const ValueKey<String>('host-sort-pick-all'),
            label: l10n.hostSortPickAll,
            icon: CatchIcons.selected,
            onPressed: picked == total ? null : onPickAll,
          ),
        ...children,
      ],
    );
  }
}
