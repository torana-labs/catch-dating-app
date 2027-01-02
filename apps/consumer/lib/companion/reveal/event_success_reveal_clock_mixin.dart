// architecture: provider-free
import 'dart:async';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';

/// Owns the room reveal clock without introducing a visual wrapper.
/// Host and attendee surfaces keep their distinct reveal and consent contracts.
mixin EventSuccessRevealClockMixin<W extends StatefulWidget> on State<W> {
  Timer? _timer;
  bool _enabled = false;

  bool get revealClockEnabled;

  @override
  void initState() {
    super.initState();
    _enabled = revealClockEnabled;
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    final enabled = revealClockEnabled;
    if (_enabled != enabled) {
      _enabled = enabled;
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!_enabled) return;
    _timer = Timer.periodic(CatchMotion.liveRevealClockTick, (_) {
      if (!mounted) return;
      // The last tick shows what the countdown was for, then it stops.
      _enabled = revealClockEnabled;
      if (!_enabled) _timer?.cancel();
      setState(() {});
    });
  }
}
