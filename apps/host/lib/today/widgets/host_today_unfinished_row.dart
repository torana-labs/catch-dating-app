import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One thing left unfinished: its day once it has one, whether it is only on
/// this phone, and how much is left.
class HostTodayUnfinishedRow extends StatelessWidget {
  const HostTodayUnfinishedRow({
    super.key,
    required this.item,
    required this.onTap,
  });

  final HostTodayUnfinished item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final day = item.day;
    return CatchEventRow(
      key: ValueKey<String>('host-today-unfinished-${item.id}'),
      title: item.name.isEmpty ? l10n.hostEventsDraftUntitled : item.name,
      date: day == null
          ? CatchIndexRowDate.none(
              item is HostTodayPhoneContacts
                  ? CatchIcons.phone
                  : CatchIcons.edit,
            )
          : CatchIndexRowDate(
              day: EventFormatters.shortWeekday(day),
              date: '${day.day}',
            ),
      support: switch (item) {
        HostTodayPhoneDraft() => l10n.hostTodayUnfinishedPhoneDraft,
        HostTodayEventDraft(:final item) when item.detailsConfigured =>
          l10n.hostTodayUnfinishedReady,
        HostTodayEventDraft() => l10n.hostTodayUnfinishedDetails,
        HostTodayWeeklyDates() => l10n.hostTodayUnfinishedWeekly,
        HostTodayEventEdit() => l10n.hostTodayUnfinishedEdit,
        HostTodayPhoneContacts() => l10n.hostTodayUnfinishedContacts,
      },
      meter: switch (item) {
        HostTodayPhoneDraft(:final left, :final total) => CatchIndexRowProgress(
          value: total - left,
          max: total,
          label: l10n.hostTodayUnfinishedProgress,
        ),
        HostTodayPhoneContacts(:final pile) => CatchIndexRowProgress(
          value: pile.total - pile.left,
          max: pile.total,
          label: l10n.hostTodayUnfinishedContactsProgress,
        ),
        HostTodayEventDraft() ||
        HostTodayWeeklyDates() ||
        HostTodayEventEdit() => null,
      },
      onTap: onTap,
      status: switch (item) {
        HostTodayPhoneDraft(:final left) when left > 0 =>
          l10n.hostTodayUnfinishedLeft(count: left),
        HostTodayEventEdit(:final edit) => l10n.hostTodayUnfinishedChanges(
          count: edit.changed.length,
        ),
        HostTodayWeeklyDates(:final dates) => l10n.hostTodayUnfinishedDates(
          count: dates.length,
        ),
        HostTodayPhoneContacts(:final pile) => l10n.hostTodayUnfinishedLeft(
          count: pile.left,
        ),
        _ => null,
      },
    );
  }
}
