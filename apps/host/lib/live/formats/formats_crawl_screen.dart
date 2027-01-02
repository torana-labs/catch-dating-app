import 'dart:async';

import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/formats/formats_crawl_body.dart';
import 'package:catch_host_app/live/formats/formats_crawl_commands_controller.dart';
import 'package:catch_host_app/live/formats/formats_crawl_controller.dart';
import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_host_app/live/formats/formats_sweep_screen.dart';
import 'package:catch_host_app/live/formats/formats_ticker.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_host_app/live/formats/widgets/formats_crawl_change_sheet.dart';
import 'package:catch_host_app/live/formats/widgets/formats_crawl_move_sheet.dart';
import 'package:catch_host_app/live/live_stepping.dart';
import 'package:catch_host_app/live/live_tools_screen.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The pub crawl, live, on the night theme: the stop the group is at, the
/// route, the groups and who has not joined, with the move sheet over it.
///
/// It watches [hostFormatsCrawlControllerProvider]. Send and move everyone
/// is the existing event broadcast (`sendEventBroadcast` through
/// `HostComposeCommands`) to everyone booked, with the next stop and when
/// to leave. Change on the next stop opens the stop editor, whose send is
/// one `changeEventCrawlStop`: the stop changes on tonight's plan and
/// everyone booked is told. Message opens the compose screen.
class HostFormatsCrawlScreen extends ConsumerStatefulWidget {
  const HostFormatsCrawlScreen({
    super.key,
    required this.organizer,
    required this.event,
    this.now,
    this.moving = false,
    this.onBack,
    this.onOpenGuests,
  });

  final Organizer organizer;
  final Event event;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  /// Opens with the move sheet up, for previews.
  final bool moving;

  /// Null pops the nearest navigator.
  final VoidCallback? onBack;

  /// Opens the door, where late guests are checked in; null hides Guests.
  final VoidCallback? onOpenGuests;

  @override
  ConsumerState<HostFormatsCrawlScreen> createState() =>
      _HostFormatsCrawlScreenState();
}

class _HostFormatsCrawlScreenState extends ConsumerState<HostFormatsCrawlScreen>
    with
        HostFormatsTicker<HostFormatsCrawlScreen>,
        HostLiveStepping<HostFormatsCrawlScreen> {
  @override
  Event get steppingEvent => widget.event;

  late bool _moving = widget.moving;
  HostFormatsLeave _leave = HostFormatsLeave.inTen;
  String? _requestId;

  /// The stop editor is up over the move sheet.
  bool _changing = false;

  /// The stop change sent last, under one id and on the plan it was made on:
  /// the same change tried again cannot apply twice, another one is new.
  ({String id, int revision, String change})? _changeRequest;

  @override
  DateTime? get fixedNow => widget.now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(
      hostFormatsCrawlControllerProvider(widget.organizer, event),
    );
    final next = state.status == HostFormatsCrawlStatus.running
        ? state.nextStop(now)
        : null;
    // One for each stop, so a failure goes when the group moves on.
    final send = ref.watch(HostComposeCommands.sendMutation(next?.stop.id));
    final change = ref.watch(
      HostFormatsCrawlCommands.changeStopMutation(next?.stop.id),
    );
    final current = state.status == HostFormatsCrawlStatus.running
        ? state.currentIndex(now)
        : -1;
    // Who is still out comes before the end.
    final steps = stepDock(onFinish: _openSweep);
    return PopScope(
      canPop: !_moving,
      onPopInvokedWithResult: (didPop, _) {
        // Why it failed is said in the sheet, so the sheet stays until then.
        if (didPop || send.isPending || change.isPending) return;
        setState(() {
          if (_changing) {
            _changing = false;
          } else {
            _moving = false;
          }
        });
      },
      child: CatchRoot(
        theme: CatchThemeMode.night,
        format: CatchFormat.nightsOut,
        child: Builder(
          builder: (context) => CatchScreen(
            key: const ValueKey<String>('host-formats-crawl-screen'),
            topBar: hostFormatsLiveTopBar(
              context,
              event: event,
              now: now,
              onBack: widget.onBack,
              status: l10n.hostFormatsCrawlTopKicker(
                host: widget.organizer.name,
                count: state.booked,
              ),
            ),
            body: HostFormatsCrawlBody(
              state: state,
              now: now,
              onGuests: widget.onOpenGuests,
              onTools: () => openHostLiveTools(context, widget.event),
              onMove: () {
                HostComposeCommands.sendMutation(next?.stop.id).reset(ref);
                setState(() {
                  _moving = true;
                  _requestId = null;
                });
              },
              onMessage: _compose,
              onSweep: _openSweep,
              onRetry: () {
                ref.invalidate(watchEventAttendeesProvider(event.id));
                ref.invalidate(watchEventSuccessPlanProvider(event.id));
              },
            ),
            dock: steps,
            overlay: _moving && _changing && next != null
                ? HostFormatsCrawlChangeSheet(
                    key: ValueKey<String>(
                      'formats-crawl-change-${next.stop.id}',
                    ),
                    stop: next,
                    number: state.stops.indexOf(next) + 1,
                    sending: change.isPending,
                    error: failedMutationError(change),
                    onChange: (title, address, message) => unawaited(
                      _changeStop(
                        state,
                        next,
                        title: title,
                        address: address,
                        message: message,
                      ),
                    ),
                  )
                : _moving && next != null
                ? HostFormatsCrawlMoveSheet(
                    from: current < 0 ? null : state.stops[current],
                    to: next,
                    host: widget.organizer.name,
                    leave: _leave,
                    sending: send.isPending,
                    error: failedMutationError(send),
                    onLeave: (leave) => setState(() {
                      _leave = leave;
                      _requestId = null;
                    }),
                    onSend: (message) => unawaited(_send(next, message)),
                    stopNumber: state.stops.indexOf(next) + 1,
                    onChange: state.canChangeStops
                        ? () {
                            HostFormatsCrawlCommands.changeStopMutation(
                              next.stop.id,
                            ).reset(ref);
                            setState(() {
                              _changing = true;
                              _changeRequest = null;
                            });
                          }
                        : null,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  void _openSweep() => unawaited(
    Navigator.of(context).push(
      // page-route: in-place -- takes the live event and its callbacks; it
      // gets a named route once it loads the event by id.
      MaterialPageRoute<void>(
        builder: (_) => HostFormatsSweepScreen(
          organizer: widget.organizer,
          event: widget.event,
        ),
      ),
    ),
  );

  void _compose() => context.pushNamed(
    Routes.hostInboxScreen.name,
    queryParameters: {'eventId': widget.event.id},
    extra: widget.organizer,
  );

  Future<void> _changeStop(
    HostFormatsCrawlState state,
    HostFormatsStop stop, {
    required String title,
    required String? address,
    required String message,
  }) async {
    final revision = state.liveControlRevision;
    if (revision == null) return;
    final changed = context.l10n.hostFormatsStopChangeSent;
    final content = '${stop.stop.id}\n$title\n$address\n$message';
    var request = _changeRequest;
    if (request == null || request.change != content) {
      request = (
        id: hostFormatsCrawlRequestId(),
        revision: revision,
        change: content,
      );
      _changeRequest = request;
    }
    final (:id, revision: madeOn, change: _) = request;
    try {
      await HostFormatsCrawlCommands.changeStopMutation(stop.stop.id).run(
        ref,
        (tx) => tx
            .get(hostFormatsCrawlCommandsProvider.notifier)
            .changeStop(
              eventId: widget.event.id,
              requestId: id,
              expectedLiveControlRevision: madeOn,
              stopId: stop.stop.id,
              title: title,
              address: address,
              message: message,
            ),
      );
    } on Object {
      // The sheet says it.
      return;
    }
    if (!mounted) return;
    setState(() {
      _changing = false;
      _changeRequest = null;
    });
    showCatchNotice(context, changed);
  }

  Future<void> _send(HostFormatsStop stop, String message) async {
    final commands = ref.read(hostComposeCommandsProvider);
    // One request id per message, so a retry cannot send it twice.
    final requestId = _requestId ??= commands.newRequestId();
    final sent = context.l10n.hostFormatsMoveSent;
    try {
      await HostComposeCommands.sendMutation(stop.stop.id).run(
        ref,
        (tx) => tx
            .get(hostComposeCommandsProvider)
            .send(
              requestId: requestId,
              eventId: widget.event.id,
              audience: HostComposeAudience.booked,
              body: message,
            ),
      );
    } on Object {
      // The sheet says it.
      return;
    }
    if (!mounted) return;
    setState(() {
      _moving = false;
      _requestId = null;
    });
    showCatchNotice(context, sent);
  }
}

/// A fresh request id for one crawl stop change.
String hostFormatsCrawlRequestId() =>
    'crawl-${DateTime.now().microsecondsSinceEpoch}';
