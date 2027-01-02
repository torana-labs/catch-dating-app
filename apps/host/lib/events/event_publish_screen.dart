import 'dart:async';

import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/data/read_models/host_event_setup_view_reads.dart';
import 'package:catch_host_app/events/event_publish_body.dart';
import 'package:catch_host_app/events/event_publish_controller.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who can see and book the event. It watches
/// [hostEventPublishControllerProvider] and commits a choice through the
/// progressive setup publication command; the setup view listener then
/// shows the result.
///
/// What the host picks shows at once, and a second pick waits for the first.
/// Once the listener delivers what a pick saved, that holds; a failed one goes
/// back.
class HostEventPublishScreen extends ConsumerStatefulWidget {
  const HostEventPublishScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  ConsumerState<HostEventPublishScreen> createState() =>
      _HostEventPublishScreenState();
}

class _HostEventPublishScreenState
    extends ConsumerState<HostEventPublishScreen> {
  /// The answers given here that the event's own read does not hold yet, in the
  /// order they were given.
  final _picks = <_Pick>[];
  final _failures = <HostEventPublishPart, Object>{};

  /// Shows [pick] while [save] runs; a later one waits for it.
  void _save(_Pick pick, Future<int> save) {
    setState(() {
      _picks.add(pick);
      _failures.clear();
    });
    unawaited(
      save.then<void>(
        (revision) {
          if (mounted) setState(() => pick.revision = revision);
        },
        // The body says why, over the answers.
        onError: (Object error) {
          if (!mounted) return;
          setState(() {
            _picks.remove(pick);
            _failures[pick.part] = writeFailure(error);
          });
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
    _picks.removeWhere((pick) => pick.isIn(saved));
    final state = _picks.fold(saved, (shown, pick) => pick.show(shown));
    void saveGuestSettings({bool? showGuestList, bool? hidePrice}) {
      if (saved.setupRevision == null) return;
      _save(
        _Pick(
          HostEventPublishPart.guests,
          (shown) => shown.picking(
            showGuestList: showGuestList,
            priceHiddenUntilBookingOpens: hidePrice,
          ),
        ),
        HostEventPublishCommands.settingsMutation.run(
          ref,
          (tx) => tx
              .get(hostEventPublishCommandsProvider.notifier)
              .saveGuestSettings(
                request: request,
                shown: saved,
                showGuestList: showGuestList,
                priceHiddenUntilBookingOpens: hidePrice,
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
          failures: _failures,
          onVisibility: (visibility) {
            if (saved.setupRevision == null) return;
            _save(
              _Pick(
                HostEventPublishPart.finding,
                (shown) => shown.picking(visibility: visibility),
              ),
              HostEventPublishCommands.settingsMutation.run(
                ref,
                (tx) => tx
                    .get(hostEventPublishCommandsProvider.notifier)
                    .saveVisibility(
                      request: request,
                      shown: saved,
                      visibility: visibility,
                    ),
              ),
            );
          },
          onShowGuestList: (on) => saveGuestSettings(showGuestList: on),
          onHidePrice: (on) => saveGuestSettings(hidePrice: on),
          onBookingMode: (mode) => _save(
            _Pick(
              HostEventPublishPart.booking,
              (shown) => shown.picking(bookingMode: mode),
            ),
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

/// One answer given here.
class _Pick {
  _Pick(this.part, this.show);

  /// The question it answers.
  final HostEventPublishPart part;

  /// The page with this answer on it.
  final HostEventPublishState Function(HostEventPublishState shown) show;

  /// The setup revision it made, once it is saved.
  int? revision;

  bool isIn(HostEventPublishState saved) =>
      switch ((revision, saved.setupRevision)) {
        (final made?, final read?) => read >= made,
        _ => false,
      };
}
