import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter/widgets.dart';

/// One event in a list: its date tile, its name, a line about it, and how full
/// it is.
///
/// It ends in one status word, such as "Full", and a chevron when it opens, or
/// in one small button, such as Restore.
class CatchEventRow extends StatelessWidget {
  const CatchEventRow({
    super.key,
    required this.title,
    required this.date,
    required this.onTap,
    this.support,
    this.meter,
    this.status,
    this.statusTone = CatchIndexRowTone.neutral,
    this.action,
    this.selected = false,
  }) : assert(action == null || status == null, 'A row has one end.');

  /// The event's name, on two lines where one is too short for it.
  final String title;

  /// The day, tinted by the event's format.
  final CatchIndexRowDate date;

  /// Null shows the event without a chevron, only to read.
  final VoidCallback? onTap;

  /// Its time, place and counts: "6:30 AM · 32 of 40 booked".
  final String? support;

  /// How full it is, as wide as the text.
  final CatchIndexRowProgress? meter;

  /// One word on where it stands: "Full", "Draft", or what it costs.
  final String? status;

  /// Red for an event that is off, green for one that filled up where that is
  /// the host's good news.
  final CatchIndexRowTone statusTone;

  /// One small button in place of the status and the chevron.
  final CatchRowEndAction? action;

  /// The event picked in this list, or open in the pane beside it.
  final bool selected;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 2,
    date: date,
    meta: support,
    progress: meter,
    selected: selected,
    onTap: onTap,
    end:
        action ??
        (status != null
            ? CatchRowEnd.value(status, tone: statusTone)
            : onTap == null
            ? const CatchRowEnd.none()
            : const CatchRowEnd.opens()),
  );
}
