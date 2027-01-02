import 'dart:async';

import 'package:catch_host_app/events/rehearsal_body.dart';
import 'package:catch_host_app/events/rehearsal_controller.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A rehearsal of one night, always on the night theme: the practice
/// badge, the plan's steps and the one to practise now, the practice door
/// and End rehearsal.
///
/// It watches [hostRehearsalControllerProvider]. Open the practice door
/// opens [HostRehearsalPracticeScreen]: the rebuilt live console, run
/// console or crawl board on the rehearsal's made-up guests, whose every
/// button is a rehearsal command. End rehearsal is the existing complete
/// command.
class HostRehearsalScreen extends ConsumerWidget {
  const HostRehearsalScreen({
    super.key,
    required this.organizerId,
    required this.sessionId,
  });

  final String organizerId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(hostRehearsalControllerProvider(sessionId));
    final end = ref.watch(EventRehearsalController.completeMutation);
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: Builder(
        builder: (context) => CatchScreen(
          key: const ValueKey<String>('host-rehearsal-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: context.l10n.hostEventsRehearsalScreenTitle,
            kicker: state.title,
            back: CatchTopBarBack(
              label: context.l10n.hostEventsRehearsalClose,
              close: true,
            ),
          ),
          body: HostRehearsalBody(
            state: state,
            onRetry: () => ref.invalidate(eventRehearsalProvider(sessionId)),
          ),
          dock: state.status != HostRehearsalStatus.running
              ? null
              : CatchDock(
                  placement: CatchDockPlacement.bar,
                  header: switch (failedMutationError(end)) {
                    null => null,
                    final error => CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.event,
                    ),
                  },
                  primary: CatchDockAction(
                    label: context.l10n.hostEventsRehearsalOpenDoor,
                    onPressed: () => context.pushNamed(
                      Routes.hostEventRehearsalPracticeScreen.name,
                      pathParameters: {
                        'organizerId': organizerId,
                        'sessionId': sessionId,
                      },
                    ),
                  ),
                  secondary: CatchDockAction(
                    label: context.l10n.hostEventsRehearsalEnd,
                    loading: end.isPending,
                    onPressed: () => unawaited(
                      EventRehearsalController.completeMutation
                          .run(
                            ref,
                            (tx) => tx
                                .get(eventRehearsalControllerProvider.notifier)
                                .complete(sessionId),
                          )
                          .then<void>((_) {}, onError: (Object _) {}),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
