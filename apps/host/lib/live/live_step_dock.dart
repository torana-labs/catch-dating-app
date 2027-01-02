import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a step button does, so the one that was pressed can say it is working.
enum HostLiveStepPress { back, pause, main }

/// The console's way on, at the foot of the page where a thumb reaches it: the
/// next step, or Finish the event on the last one, with Pause beside it. While
/// paused: Resume, with Back a step. Without a pause command Back a step stands
/// beside the next. Why the last one failed stands over them until the next
/// try.
class HostLiveStepDock extends CatchDock {
  HostLiveStepDock(
    AppLocalizations l10n, {
    super.key,
    required HostLiveState state,
    required VoidCallback onNext,
    required VoidCallback onBack,
    required VoidCallback onFinish,
    VoidCallback? onPause,
    VoidCallback? onResume,

    /// The command on its way.
    HostLiveStepPress? working,
    Object? error,
  }) : super(
         header: error == null
             ? null
             : CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
         primary: state.paused && onResume != null
             ? CatchDockAction(
                 key: const ValueKey<String>('host-live-resume'),
                 label: l10n.hostLiveResume,
                 icon: CatchIcons.play,
                 loading: working == HostLiveStepPress.main,
                 onPressed: onResume,
               )
             : CatchDockAction(
                 label: switch (state.nextStep) {
                   null => l10n.hostLiveFinish,
                   final next => l10n.hostLiveNext(step: next.step.title),
                 },
                 loading: working == HostLiveStepPress.main,
                 onPressed: state.nextStep == null ? onFinish : onNext,
               ),
         secondary:
             !(state.paused && onResume != null) &&
                 onPause != null &&
                 state.stepStartedAt != null
             ? CatchDockAction(
                 key: const ValueKey<String>('host-live-pause'),
                 label: l10n.hostLivePause,
                 loading: working == HostLiveStepPress.pause,
                 onPressed: onPause,
               )
             : state.activeIndex == 0
             ? null
             : CatchDockAction(
                 label: l10n.hostLiveBackStep,
                 loading: working == HostLiveStepPress.back,
                 onPressed: onBack,
               ),
       );

  /// Whether the event has a step to go on from.
  static bool shownFor(HostLiveState state) =>
      state.status == HostLiveStatus.running && state.steps.isNotEmpty;
}
