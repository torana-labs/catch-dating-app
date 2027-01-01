import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_host_app/today/widgets/host_today_unfinished_row.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pick up where you left off: contacts picked for a wedding, then the nearest
/// unfinished drafts, each opening where it stopped, and the way to every
/// draft when there are more. What the host started connecting comes last: it
/// has no day to be ready for.
class HostTodayUnfinishedSection extends StatelessWidget {
  const HostTodayUnfinishedSection({
    super.key,
    required this.items,
    required this.onOpen,
    this.connections = const <HostAttentionItem>[],
    required this.onOpenConnection,
    required this.onViewAll,
  });

  final List<HostTodayUnfinished> items;
  final ValueChanged<HostTodayUnfinished> onOpen;
  final List<HostAttentionItem> connections;
  final ValueChanged<HostAttentionItem> onOpenConnection;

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
        for (final (item, copy) in [
          for (final item in connections)
            (item, HostAttentionCopy.of(item, l10n)),
        ])
          CatchIndexRow(
            key: ValueKey<String>('host-today-connection-${item.id}'),
            title: copy.title,
            date: CatchIndexRowDate.none(switch (item.destination.route) {
              HostAttentionDestinationRoute.hostOrganizerPayments =>
                CatchIcons.card,
              HostAttentionDestinationRoute.hostOrganizerMessaging =>
                CatchIcons.chat,
              _ => CatchIcons.web,
            }),
            meta: copy.body,
            onTap: () => onOpenConnection(item),
            end: const CatchRowEnd.opens(),
          ),
      ],
    );
  }
}
