import 'package:catch_ui/src/components/catch_button.dart';
import 'package:flutter/widgets.dart';

/// [status] is the system's info tone, in indigo; [neutral] is the plain
/// grey tile for a note that is neither help nor a warning.
enum CatchNoticeTone { status, success, warning, danger, event, neutral }

/// A button under an in-page notice: "Try again", "Offer places". It says what
/// it does; the notice decides how it looks.
@immutable
class CatchNoticeAction {
  const CatchNoticeAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.status = CatchButtonStatus.idle,
  });

  final Key? key;
  final String label;

  /// Null while the action can't be taken.
  final VoidCallback? onPressed;

  /// [CatchButtonStatus.loading] while the action runs: a spinner in place of
  /// the label, and no second press.
  final CatchButtonStatus status;
}
