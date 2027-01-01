import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A piece says that it shows a failed read, so the app's frame does not say
/// it again. [onScreen] turns false when the piece goes away, or when another
/// tab or page covers it.
class CatchFailureShown extends Notification {
  const CatchFailureShown(this.onScreen);

  final ValueListenable<bool> onScreen;
}

/// Sends [CatchFailureShown] for a piece each time it comes on screen with a
/// failed read. The kit's own pieces use it, so a screen has nothing to
/// remember.
mixin CatchShownFailure<T extends StatefulWidget> on State<T> {
  final _onScreen = ValueNotifier<bool>(false);

  /// Whether the piece shows a failed read now.
  bool get showsFailure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
  }

  @override
  void dispose() {
    _onScreen.value = false;
    super.dispose();
  }

  void _tell() {
    // Another tab, or a page under this one, keeps its widgets but not its
    // tickers.
    final shown = showsFailure && TickerMode.valuesOf(context).enabled;
    if (shown == _onScreen.value) return;
    _onScreen.value = shown;
    if (shown) CatchFailureShown(_onScreen).dispatch(context);
  }
}
