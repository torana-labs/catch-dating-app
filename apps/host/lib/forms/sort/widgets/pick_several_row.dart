import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pick several and Pick all above a list. Picking needs more than one person
/// to pick from.
class HostPickSeveralRow extends StatelessWidget {
  const HostPickSeveralRow({
    super.key,
    required this.picked,
    required this.total,
    this.onPicking,
    this.onPickAll,
  });

  /// How many are picked; null while not picking.
  final int? picked;

  /// How many could be.
  final int total;

  /// Starts and stops picking.
  final VoidCallback? onPicking;
  final VoidCallback? onPickAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = this.picked;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      wrap: true,
      children: [
        if (onPicking != null && (total > 1 || picked != null))
          CatchButton(
            key: const ValueKey<String>('host-sort-pick'),
            label: picked == null
                ? l10n.hostSortPickSeveral
                : l10n.hostSortPickDone,
            leading: CatchIcon(
              picked == null ? CatchIcons.checklist : CatchIcons.close,
            ),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            onPressed: onPicking,
          ),
        if (picked != null && onPickAll != null)
          CatchButton(
            key: const ValueKey<String>('host-sort-pick-all'),
            label: l10n.hostSortPickAll,
            leading: CatchIcon(CatchIcons.selected),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            onPressed: picked == total ? null : onPickAll,
          ),
      ],
    );
  }
}
