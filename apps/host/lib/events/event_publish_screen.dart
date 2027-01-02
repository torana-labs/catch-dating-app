import 'dart:async';

import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/data/read_models/host_event_setup_view_reads.dart';
import 'package:catch_host_app/events/event_publish_body.dart';
import 'package:catch_host_app/events/event_publish_controller.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who can see and book the event. It watches
/// [hostEventPublishControllerProvider] and commits a choice through the
/// progressive setup publication command; the setup view listener then
/// shows the result.
///
/// What the host picks shows at once. The next state the listener delivers
/// takes over, and a failed save goes back to what holds.
class HostEventPublishScreen extends ConsumerStatefulWidget {
  const HostEventPublishScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  ConsumerState<HostEventPublishScreen> createState() =>
      _HostEventPublishScreenState();
}

class _HostEventPublishScreenState
    extends ConsumerState<HostEventPublishScreen> {
  /// The state with the pick that is being saved; null when none is.
  HostEventPublishState? _picked;

  /// The question last answered here, which says it when that is not saved.
  HostEventPublishPart? _answered;

  /// Shows [picked], an answer in [part], while [save] runs.
  void _save(
    HostEventPublishPart part,
    HostEventPublishState picked,
    Future<void> save,
  ) {
    setState(() {
      _picked = picked;
      _answered = part;
    });
    unawaited(
      save.then<void>(
        (_) {},
        // The body says why, over the answers.
        onError: (Object _) {
          if (mounted) setState(() => _picked = null);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final l10n = context.l10n;
    final provider = hostEventPublishControllerProvider(request);
    final saved = ref.watch(provider);
    ref.listen(provider, (_, _) {
      if (_picked != null) setState(() => _picked = null);
    });
    final state = _picked ?? saved;
    final saves = [
      HostEventPublishCommands.settingsMutation,
      HostEventPublishCommands.bookingMutation,
    ];
    keepNewestMutationFailure(ref, saves);
    final states = [for (final save in saves) ref.watch(save)];
    final saving = states.any((state) => state.isPending);
    final error = states.map(failedMutationError).nonNulls.firstOrNull;
    void saveSettings(
      HostEventPublishPart part,
      HostEventPublishState picked, {
      String? listing,
      bool? showGuestList,
      bool? priceHiddenUntilBookingOpens,
    }) {
      final revision = saved.setupRevision;
      if (revision == null) return;
      _save(
        part,
        picked,
        HostEventPublishCommands.settingsMutation.run(
          ref,
          (tx) => tx
              .get(hostEventPublishCommandsProvider.notifier)
              .saveSettings(
                request: request,
                expectedSetupRevision: revision,
                published: picked.published,
                listing: listing,
                showGuestList: showGuestList,
                priceHiddenUntilBookingOpens: priceHiddenUntilBookingOpens,
              ),
        ),
      );
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-publish-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostEventsLinkPublish,
          kicker: state.eventTitle,
        ),
        body: HostEventPublishBody(
          state: state,
          saving: saving,
          failure: switch ((_answered, error)) {
            (final part?, final error?) => (part: part, error: error),
            _ => null,
          },
          onVisibility: (visibility) {
            final picked = saved.picking(visibility: visibility);
            saveSettings(
              HostEventPublishPart.finding,
              picked,
              listing: picked.published ? picked.listing : null,
            );
          },
          onShowGuestList: (on) => saveSettings(
            HostEventPublishPart.guests,
            saved.picking(showGuestList: on),
            showGuestList: on,
          ),
          onHidePrice: (on) => saveSettings(
            HostEventPublishPart.guests,
            saved.picking(priceHiddenUntilBookingOpens: on),
            priceHiddenUntilBookingOpens: on,
          ),
          onBookingMode: (mode) => _save(
            HostEventPublishPart.booking,
            saved.picking(bookingMode: mode),
            HostEventPublishCommands.bookingMutation.run(
              ref,
              (tx) => tx
                  .get(hostEventPublishCommandsProvider.notifier)
                  .saveBookingMode(request: request, mode: mode),
            ),
          ),
          onRetry: () => ref
            ..invalidate(
              privateEventSetupViewProvider(
                organizerId: request.organizerId,
                eventId: request.eventId,
              ),
            )
            ..invalidate(
              managerEventSetupDefaultsViewProvider(request.organizerId),
            ),
        ),
      ),
    );
  }
}
