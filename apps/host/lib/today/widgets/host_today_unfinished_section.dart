import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_host_app/today/widgets/host_today_unfinished_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pick up where you left off: contacts picked for a wedding, then the nearest
/// unfinished drafts, each opening where it stopped, and the way to every
/// draft when there are more.
class HostTodayUnfinishedSection extends StatelessWidget {
  const HostTodayUnfinishedSection({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onViewAll,
  });

  final List<HostTodayUnfinished> items;
  final ValueChanged<HostTodayUnfinished> onOpen;

  /// Opens the Events tab, which lists every draft.
  final VoidCallback onViewAll;

  /// The drafts Today has room for.
  static const shown = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final drafts = [
      for (final item in items)
        if (item is! HostTodayPhoneContacts) item,
    ];
    return CatchSection(
      key: const ValueKey<String>('host-today-unfinished'),
      title: l10n.hostTodayUnfinishedTitle,
      action: drafts.length > shown
          ? CatchSectionAction.opens(
              label: l10n.hostTodayUnfinishedAll(count: drafts.length),
              onPressed: onViewAll,
            )
          : null,
      children: [
        for (final item in [
          ...items.whereType<HostTodayPhoneContacts>(),
          ...drafts.take(shown),
        ])
          HostTodayUnfinishedRow(item: item, onTap: () => onOpen(item)),
      ],
    );
  }
}
