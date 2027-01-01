import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One thing left unfinished: its day and time once it has them, whether it
/// is only on this phone, and how much is left. Today and the Events tab draw
/// the same row, so a draft says the same in both.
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
    return CatchIndexRow(
      key: ValueKey<String>('host-today-unfinished-${item.id}'),
      title: item.name.isEmpty ? l10n.hostEventsDraftUntitled : item.name,
      date: day == null
          ? CatchIndexRowDate.none(
              item is HostTodayPhoneContacts
                  ? CatchIcons.people
                  : CatchIcons.edit,
            )
          : CatchIndexRowDate(
              day: EventFormatters.shortWeekday(day),
              date: '${day.day}',
            ),
      meta: switch (item) {
        HostTodayPhoneDraft(:final start?) => l10n.hostEventsDraftOnPhoneAt(
          time: EventFormatters.time(start),
        ),
        HostTodayPhoneDraft() => l10n.hostEventsDraftOnPhone,
        HostTodayEventDraft(:final day, :final item) =>
          item.detailsConfigured
              ? l10n.hostEventsDraftReady(time: EventFormatters.time(day))
              : l10n.hostEventsDraftDetails(time: EventFormatters.time(day)),
        HostTodayWeeklyDates() => l10n.hostTodayUnfinishedWeekly,
        HostTodayEventEdit() => l10n.hostTodayUnfinishedEdit,
        HostTodayPhoneContacts() => l10n.hostTodayUnfinishedContacts,
      },
      progress: switch (item) {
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
      end: switch (item) {
        HostTodayPhoneDraft(:final left) when left > 0 => CatchRowEnd.value(
          l10n.hostTodayUnfinishedLeft(count: left),
        ),
        HostTodayEventEdit(:final edit) => CatchRowEnd.value(
          l10n.hostTodayUnfinishedChanges(count: edit.changed.length),
        ),
        HostTodayWeeklyDates(:final dates) => CatchRowEnd.value(
          l10n.hostTodayUnfinishedDates(count: dates.length),
        ),
        HostTodayPhoneContacts(:final pile) => CatchRowEnd.value(
          l10n.hostTodayUnfinishedLeft(count: pile.left),
        ),
        _ => const CatchRowEnd.opens(),
      },
    );
  }
}
