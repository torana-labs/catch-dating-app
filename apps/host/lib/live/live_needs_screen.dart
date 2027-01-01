import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_needs_body.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Every open need tonight, on the night theme, from the console's own
/// controller; back returns to the console.
class HostLiveNeedsScreen extends ConsumerWidget {
  const HostLiveNeedsScreen({
    super.key,
    required this.organizer,
    required this.event,
    required this.onOpenGuests,
    this.now,
  });

  final Organizer organizer;
  final Event event;
  final VoidCallback onOpenGuests;

  /// A fixed clock for previews and tests; null reads the app clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(hostLiveControllerProvider(event));
    final clock = now ?? ref.read(appClockProvider).now();
    final alerts = ref.watch(
      hostLiveNightAlertsProvider(event, hostLiveAlertMinute(clock)),
    );
    final needsError = state.needsError ?? alerts.error;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        for (final need in state.needs)
          if (need is HostLiveArrivalNeed)
            EventSuccessController.resolveLateArrivalMutation(need.id),
      ],
      errorContext: AppErrorContext.event,
    );
    final actions = HostLiveActions(
      context: context,
      ref: ref,
      organizer: organizer,
      event: event,
      onOpenGuests: onOpenGuests,
      now: now,
    );
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen(
        key: const ValueKey<String>('host-live-needs-screen'),
        topBar: hostLiveTopBar(context, event: event, now: clock),
        body: HostLiveNeedsBody(
          needs: state.needs,
          now: clock,
          checking: state.needsChecking || alerts.checking,
          error: needsError,
          onRetry: () => ref
              .read(hostLiveReadActionsProvider)
              .retry(event, error: needsError),
          onOpenNeed: (need) => actions.openNeed(state, need),
          alerts: alerts,
        ),
      ),
    );
  }
}
