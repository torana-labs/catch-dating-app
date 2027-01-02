import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter/widgets.dart';

/// One thing that waits for someone: what it is, a line about it, and either a
/// tap that opens it or one [action] that does it here.
///
/// Several tasks of one kind are one row with a count that opens the list.
class CatchTaskRow extends StatelessWidget {
  /// Tapping the row opens the task.
  const CatchTaskRow({
    super.key,
    required this.title,
    required this.onTap,
    this.support,
    this.tone,
  }) : action = null;

  /// One button does the task: Send, Join, Retry.
  const CatchTaskRow.action({
    super.key,
    required this.title,
    required CatchRowEndAction this.action,
    this.support,
    this.tone,
  }) : onTap = null;

  final String title;

  /// Null while it can't open; the row keeps its chevron.
  final VoidCallback? onTap;
  final CatchRowEndAction? action;

  /// Why it waits. It wraps and is never cut.
  final String? support;

  /// The dot before the text: neutral a plain fact, success done, warning needs
  /// a look, danger failed or stopped, info on its way. Null draws none; give
  /// every row of a list a dot or none, so their titles line up.
  final CatchIndexRowTone? tone;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 12,
    marker: tone,
    meta: support,
    onTap: onTap,
    end: action ?? const CatchRowEnd.opens(),
  );
}
