import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One event draft that is only on this phone, as a system list row: its day
/// once it has one, its name, and that it is on this phone. It draws nothing
/// of its own.
class HostEventsPhoneDraftRow extends StatelessWidget {
  const HostEventsPhoneDraftRow({super.key, required this.draft, this.onTap});

  final EventDraft draft;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = (draft.name ?? '').trim();
    final day = DateTime.tryParse(draft.eventLocalDate ?? '');
    final start = day == null || draft.eventLocalStartTime == null
        ? null
        : DateTime.tryParse(
            '${draft.eventLocalDate}T${draft.eventLocalStartTime}',
          );
    return CatchIndexRow(
      title: name.isEmpty ? l10n.hostEventsDraftUntitled : name,
      onTap: onTap,
      date: day == null
          ? null
          : CatchIndexRowDate(
              day: EventFormatters.shortWeekday(day),
              date: '${day.day}',
            ),
      icon: day == null ? CatchIcons.edit : null,
      meta: start == null
          ? l10n.hostEventsDraftOnPhone
          : l10n.hostEventsDraftOnPhoneAt(time: EventFormatters.time(start)),
      end: CatchRowEnd.value(l10n.hostEventsDraftStatus),
    );
  }
}
