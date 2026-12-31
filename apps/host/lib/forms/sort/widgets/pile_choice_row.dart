import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The three piles as buttons. The one they are in already is filled.
class HostPileChoiceRow extends StatelessWidget {
  const HostPileChoiceRow({super.key, required this.onMove, this.pile});

  /// Null while a move cannot be made.
  final ValueChanged<HostApplicationPile>? onMove;
  final HostApplicationPile? pile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      children: [
        for (final choice in hostSortChoices)
          Expanded(
            child: CatchButton(
              key: ValueKey<String>('host-sort-dock-${choice.name}'),
              label: hostPileText(l10n, choice),
              variant: pile == choice
                  ? CatchButtonVariant.primary
                  : CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onMove == null ? null : () => onMove!(choice),
            ),
          ),
      ],
    );
  }
}
