import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter/widgets.dart';

/// The second line and the next step of [reason], whichever reason it is.
({String? message, CatchEmptyAction? action}) catchEmptyWords(
  CatchEmptyReason reason,
) => switch (reason) {
  CatchEmptyFirstUse(:final message, :final action) ||
  CatchEmptyNeedsFirst(
    :final message,
    :final action,
  ) => (message: message, action: action),
  CatchEmptyNoMatch(:final message, :final clear) => (
    message: message,
    action: clear,
  ),
  CatchEmptyGone(:final message, :final back) => (
    message: message,
    action: back,
  ),
  CatchEmptyLocked(:final message, :final action) => (
    message: message,
    action: action,
  ),
  // The ways to start are rows of their own.
  CatchEmptyWaysToStart(:final message) => (message: message, action: null),
  CatchEmptyFillsItself(:final message) ||
  CatchEmptyAllClear(:final message) => (message: message, action: null),
  CatchEmptyPickOne() => (message: null, action: null),
};

/// The rows a section shows for [reason], in place of the ones it has not got:
/// one row with its action at the end, or a row for each way to start.
List<Widget> catchEmptyReasonRows(CatchEmptyReason reason) {
  if (reason case CatchEmptyWaysToStart(
    :final first,
    :final second,
    :final others,
  )) {
    return [
      for (final way in [first, second, ...others])
        CatchIndexRow(
          key: way.key,
          icon: way.icon,
          title: way.title,
          titleMaxLines: 2,
          subtitle: way.message,
          density: CatchIndexRowSize.roomy,
          onTap: way.onTap,
          end: const CatchRowEnd.opens(),
        ),
    ];
  }
  final (:message, :action) = catchEmptyWords(reason);
  return [
    CatchIndexRow(
      title: reason.title,
      titleMaxLines: 3,
      subtitle: message,
      onTap: null,
      end: action == null
          ? const CatchRowEnd.none()
          : CatchRowEnd.action(
              key: action.key,
              label: action.label,
              onPressed: action.onPressed,
            ),
    ),
  ];
}
