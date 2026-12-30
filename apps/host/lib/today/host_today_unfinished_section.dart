import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pick up where you left off: the nearest unfinished drafts, each opening
/// where it stopped, and the way to all of them when there are more.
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

  /// The rows Today has room for.
  static const shown = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      key: const ValueKey<String>('host-today-unfinished'),
      title: l10n.hostTodayUnfinishedTitle,
      action: items.length > shown
          ? CatchSectionAction.opens(
              label: l10n.hostTodayUnfinishedAll(count: items.length),
              onPressed: onViewAll,
            )
          : null,
      children: [
        for (final item in items.take(shown))
          _UnfinishedRow(item: item, onTap: () => onOpen(item)),
      ],
    );
  }
}

class _UnfinishedRow extends StatelessWidget {
  const _UnfinishedRow({required this.item, required this.onTap});

  final HostTodayUnfinished item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final day = item.day;
    return CatchIndexRow(
      key: ValueKey<String>('host-today-unfinished-${item.id}'),
      title: item.name.isEmpty ? l10n.hostEventsDraftUntitled : item.name,
      date: day == null
          ? null
          : CatchIndexRowDate(
              day: EventFormatters.shortWeekday(day),
              date: '${day.day}',
            ),
      icon: day == null ? CatchIcons.edit : null,
      meta: switch (item) {
        HostTodayPhoneDraft() => l10n.hostTodayUnfinishedPhoneDraft,
        HostTodayEventDraft(:final item) when item.detailsConfigured =>
          l10n.hostTodayUnfinishedReady,
        HostTodayEventDraft() => l10n.hostTodayUnfinishedDetails,
      },
      progress: switch (item) {
        HostTodayPhoneDraft(:final left, :final total) => CatchIndexRowProgress(
          value: total - left,
          max: total,
          label: l10n.hostTodayUnfinishedProgress,
        ),
        HostTodayEventDraft() => null,
      },
      onTap: onTap,
      end: switch (item) {
        HostTodayPhoneDraft(:final left) when left > 0 => CatchRowEnd.value(
          l10n.hostTodayUnfinishedLeft(count: left),
        ),
        _ => const CatchRowEnd.opens(),
      },
    );
  }
}
