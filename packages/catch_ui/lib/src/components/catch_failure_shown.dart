import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A piece says that it shows a failed read, so the app's frame does not say
/// it again. [onScreen] turns false when the piece goes away, or when another
/// tab or page covers it.
class CatchFailureShown extends Notification {
  const CatchFailureShown(this.onScreen);

  final ValueListenable<bool> onScreen;
}
