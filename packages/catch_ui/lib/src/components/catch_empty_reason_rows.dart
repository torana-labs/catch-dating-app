import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:flutter/widgets.dart';

/// What a reason says, whichever reason it is and wherever it is drawn.
typedef CatchEmptyWords = ({
  String title,
  String? message,
  IconData? icon,
  CatchEmptyAction? action,
});

/// The words of [reason].
CatchEmptyWords catchEmptyWords(CatchEmptyReason reason) => switch (reason) {
  CatchEmptyWaysToStart(:final title, :final message) => (
    title: title,
    message: message,
    icon: null,
    action: null,
  ),
  CatchEmptyFirstUse(:final title, :final message, :final action) => (
    title: title,
    message: message,
    icon: null,
    action: action,
  ),
  CatchEmptyNoMatch(:final title, :final message, :final clear) => (
    title: title,
    message: message,
    icon: null,
    action: clear,
  ),
  CatchEmptyNeedsFirst(
    :final title,
    :final message,
    :final icon,
    :final action,
  ) =>
    (title: title, message: message, icon: icon, action: action),
  CatchEmptyFillsItself(:final title, :final message, :final icon) => (
    title: title,
    message: message,
    icon: icon,
    action: null,
  ),
  CatchEmptyAllClear(:final title, :final message) => (
    title: title,
    message: message,
    icon: CatchIcons.success,
    action: null,
  ),
  CatchEmptyLocked(:final title, :final message, :final action) => (
    title: title,
    message: message,
    icon: CatchIcons.locked,
    action: action,
  ),
  CatchEmptyGone(:final title, :final message, :final icon, :final back) => (
    title: title,
    message: message,
    icon: icon,
    action: back,
  ),
  CatchEmptyPickOne(:final title, :final icon) => (
    title: title,
    message: null,
    icon: icon,
    action: null,
  ),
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
  final (:title, :message, :icon, :action) = catchEmptyWords(reason);
  return [
    CatchIndexRow(
      title: title,
      titleMaxLines: 3,
      subtitle: message,
      // A cleared list keeps its tick; other icons are for a whole page.
      icon: reason is CatchEmptyAllClear ? icon : null,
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
