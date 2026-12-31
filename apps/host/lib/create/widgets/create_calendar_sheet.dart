import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// What the calendar over the When step picks.
enum CreateCalendar { date, endDate }

/// Pick a date past the day strip: the calendar in a contained sheet with
/// the host's other events marked, and Use with the picked day. The date an
/// event ends on comes from the same sheet, open on the dates it can be.
class CreateCalendarSheet extends StatelessWidget {
  const CreateCalendarSheet({
    super.key,
    this.picks = CreateCalendar.date,
    this.draft,
    required this.today,
    required this.value,
    required this.marked,
    required this.onChanged,
    required this.onUse,
    this.last,
  });

  final CreateCalendar picks;

  /// The event whose end date is picked; a start date needs none.
  final EventDraft? draft;
  final DateTime today;

  /// The day picked in the sheet so far.
  final DateTime? value;

  /// Days the host already has something on.
  final List<DateTime> marked;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onUse;

  /// The last day an event can start on. Null leaves it open-ended.
  final DateTime? last;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final draft = this.draft;
    final ends = picks == CreateCalendar.endDate && draft != null
        ? createEndDates(draft)
        : null;
    final title = ends == null
        ? l10n.hostCreatePickDate
        : l10n.hostCreateEndDate;
    final value = this.value;
    return CatchSheet.contained(
      key: const ValueKey<String>('create-calendar-sheet'),
      title: title,
      footer: CatchButton(
        key: const ValueKey<String>('create-use-date'),
        label: value == null
            ? title
            : l10n.hostCreateUseDate(
                date: DateFormat('EEE d MMM', locale).format(value),
              ),
        fullWidth: true,
        onPressed: value == null ? null : onUse,
      ),
      child: CatchCalendar(
        month: value ?? today,
        label: title,
        value: value,
        min: ends?.first ?? today,
        max: ends?.last ?? last,
        marked: marked,
        markedLabel: marked.isEmpty ? null : l10n.hostCreateAlreadyOn,
        onChanged: onChanged,
      ),
    );
  }
}
