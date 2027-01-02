import 'package:catch_ui/src/components/catch_button.dart';
import 'package:flutter/widgets.dart';

/// The rest of a list, one tap away: the last row of a `CatchSection`, for the
/// next page from the server or the rows a short list holds back.
@immutable
class CatchSectionMore {
  const CatchSectionMore({
    this.key,
    required this.label,
    required this.onPressed,
    this.status = CatchButtonStatus.idle,
    this.error,
  });

  final Key? key;

  /// What the tap brings: "Show 12 more", "Show fewer". After a failure, what
  /// it tries: "Try again".
  final String label;
  final VoidCallback onPressed;

  /// While the rows load, a spinner ends the row and a second tap does nothing.
  final CatchButtonStatus status;

  /// Why the last try brought nothing, above the [label]. The app's own strip
  /// then stays quiet, so it is said once.
  final String? error;
}
