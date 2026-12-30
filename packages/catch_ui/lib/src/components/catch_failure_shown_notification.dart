import 'package:flutter/widgets.dart';

/// Signals that a part of the screen now says it could not be loaded.
///
/// The app frame says once that something is missing when no screen does. It
/// listens for this, so it does not repeat what a part already says.
class CatchFailureShownNotification extends Notification {
  const CatchFailureShownNotification();
}
