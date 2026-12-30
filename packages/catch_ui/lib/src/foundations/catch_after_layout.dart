// catch_ui: internal
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Runs [update] now, or once the frame is done if one is being laid out or
/// painted.
///
/// A page whose content changed can move its own scroll offset while it lays
/// out, when nothing may ask for a rebuild. Whatever follows the page's scroll
/// updates through this. It drops the update if [state] has gone by then.
void runAfterLayout(State state, VoidCallback update) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
    update();
    return;
  }
  scheduler.addPostFrameCallback((_) {
    if (state.mounted) update();
  });
}
