import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Optional setup a host can do when they have time, one row a step, with
/// Hide for a host who wants none of it.
class HostTodaySetupSection extends StatelessWidget {
  const HostTodaySetupSection({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onHide,
    this.hiding = false,
    this.hideError,
  });

  final List<HostAttentionItem> items;
  final ValueChanged<HostAttentionItem> onOpen;
  final VoidCallback onHide;
  final bool hiding;

  /// Why the steps could not be hidden.
  final Object? hideError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostTodaySetupTitle,
      action: CatchSectionAction(
        label: l10n.hostTodaySetupHide,
        busy: hiding,
        onPressed: onHide,
      ),
      children: [
        if (hideError case final error?) CatchLocalizedErrorBanner(error),
        for (final item in items)
          HostAttentionRow(
            key: ValueKey<String>('host-today-setup-${item.kind.name}'),
            item: item,
            onOpen: () => onOpen(item),
          ),
      ],
    );
  }
}
