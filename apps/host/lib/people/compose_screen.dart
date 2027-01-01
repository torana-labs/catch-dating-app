import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/compose_body.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/widgets/compose_review_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Writing one message to an event's guests: who it goes to, the message
/// and the event, then Send to N.
///
/// It watches [hostComposeControllerProvider], keeps the draft, the
/// audience and the event on this phone until it is sent, and shows who the message reaches and its exact
/// words before it sends them, under a request id that changes whenever the
/// draft does.
class HostComposeScreen extends ConsumerStatefulWidget {
  const HostComposeScreen({
    super.key,
    this.organizerId,
    this.eventId,
    this.audience,
    this.now,
  });

  /// The organizer writing; null uses the one selected in the Host app.
  final String? organizerId;

  /// The event to message; null starts on the next event.
  final String? eventId;

  /// Who to message; null starts on the booked guests.
  final HostComposeAudience? audience;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostComposeScreen> createState() => _HostComposeScreenState();
}

class _HostComposeScreenState extends ConsumerState<HostComposeScreen>
    with FormDraftKeeping {
  final _message = TextEditingController();
  late HostComposeAudience _audience =
      widget.audience ?? HostComposeAudience.booked;

  /// The host picked an audience; until then an event with no one booked
  /// but a waitlist starts on the waitlist.
  late bool _audienceChosen = widget.audience != null;
  String? _eventId;
  String? _requestId;
  late final DateTime _openedAt =
      widget.now ?? ref.read(appClockProvider).now();

  @override
  void initState() {
    super.initState();
    _eventId = widget.eventId;
    _message.addListener(_draftChanged);
  }

  @override
  void dispose() {
    _message
      ..removeListener(_draftChanged)
      ..dispose();
    super.dispose();
  }

  void _draftChanged() {
    _requestId = null;
    setState(() {});
    keepDraft();
  }

  @override
  Map<String, Object?>? get draftValues => _message.text.trim().isEmpty
      ? null
      : {
          'message': _message.text,
          'eventId': ?_eventId,
          if (_audienceChosen) 'audience': _audience.name,
        };

  @override
  void restoreDraft(Map<String, Object?> values) {
    if (values['message'] case final String message) _message.text = message;
    if (values['eventId'] case final String eventId) _eventId = eventId;
    final audience = HostComposeAudience.values
        .where((audience) => audience.name == values['audience'])
        .firstOrNull;
    if (audience != null && widget.audience == null) {
      _audience = audience;
      _audienceChosen = true;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = ref.watch(hostPeopleOrganizerProvider(widget.organizerId));
    final organizer = scope.organizer;
    final organizerId = widget.organizerId ?? organizer?.id;
    // One about a given event is apart from one started with none.
    watchDraft(
      organizerId == null
          ? null
          : 'event-message/$organizerId/${widget.eventId ?? ''}',
    );
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostComposeCommands.reviewMutation,
        HostComposeCommands.sendReviewedMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    final sending =
        ref.watch(HostComposeCommands.reviewMutation).isPending ||
        ref.watch(HostComposeCommands.sendReviewedMutation).isPending;
    final state = organizerId == null && scope.error != null
        ? HostComposeState(status: HostComposeStatus.error, error: scope.error)
        : organizerId == null
        ? const HostComposeState.loading()
        : ref.watch(
            hostComposeControllerProvider(
              HostComposeRequest(
                organizerId: organizerId,
                eventId: _eventId,
                now: _openedAt,
              ),
            ),
          );
    if (!_audienceChosen &&
        state.status == HostComposeStatus.ready &&
        state.booked == 0 &&
        state.waitlisted > 0) {
      _audience = HostComposeAudience.waitlist;
    }
    final recipients = state.recipients(_audience);
    final event = state.event;
    final ready =
        state.status == HostComposeStatus.ready &&
        event != null &&
        recipients > 0 &&
        _message.text.trim().isNotEmpty;
    // Leaving while it sends would hide whether it went out.
    return PopScope(
      canPop: !sending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-compose-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(label: l10n.hostPeopleClose, close: true),
          ),
          body: HostComposeBody(
            state: state,
            organizerName: organizer?.name ?? '',
            audience: _audience,
            message: _message,
            sending: sending,
            onAudience: (audience) => setState(() {
              _audience = audience;
              _audienceChosen = true;
              _requestId = null;
              keepDraft();
            }),
            onTemplate: event == null
                ? null
                : (template) {
                    // It never replaces what the host wrote.
                    final written = _message.text.trimRight();
                    _message
                      ..text = [
                        if (written.isNotEmpty) written,
                        hostComposeTemplateBody(context.l10n, template, event),
                      ].join('\n')
                      ..selection = TextSelection.collapsed(
                        offset: _message.text.length,
                      );
                  },
            onEvent: (event) => setState(() {
              _eventId = event.id;
              _requestId = null;
              keepDraft();
            }),
            onCreateEvent:
                organizerId != null &&
                    ref.watch(
                      hostCanProvider(organizerId, OrganizerPermission.events),
                    )
                ? () => unawaited(
                    context.pushNamed(
                      Routes.hostCreateEventScreen.name,
                      pathParameters: {'organizerId': organizerId},
                    ),
                  )
                : null,
            onRetry: () {
              if (state.error case final error?) {
                ref
                    .read(hostComposeReadActionsProvider)
                    .retryHostComposeReads(error);
              }
            },
          ),
          dock: state.status == HostComposeStatus.ready
              ? CatchDock(
                  primary: CatchDockAction(
                    label: l10n.hostPeopleComposeSend(count: recipients),
                    icon: CatchIcons.send,
                    loading: sending,
                    onPressed: ready && !sending
                        ? () => unawaited(_send(event))
                        : null,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Future<void> _send(Event event) async {
    final requestId = _requestId ??= ref
        .read(hostComposeCommandsProvider)
        .newRequestId();
    final audience = _audience;
    final body = _message.text.trim();
    final drop = dropDraft;
    try {
      final review = await HostComposeCommands.reviewMutation.run(
        ref,
        (tx) => tx
            .get(hostComposeCommandsProvider)
            .review(
              requestId: requestId,
              eventId: event.id,
              audience: audience,
              body: body,
            ),
      );
      if (!mounted) return;
      final approved = await showCatchBottomSheet<bool>(
        context: context,
        builder: (_) => HostComposeReviewSheet(review: review),
      );
      if (approved != true || !mounted) return;
      final result = await HostComposeCommands.sendReviewedMutation.run(
        ref,
        (tx) => tx
            .get(hostComposeCommandsProvider)
            .sendReviewed(
              requestId: requestId,
              eventId: event.id,
              audience: audience,
              body: body,
              review: review,
            ),
      );
      if (result.status != EventUpdateStatus.refused) await drop();
      if (!mounted) return;
      final l10n = context.l10n;
      // What changed between the last look and the send is said again.
      if (result.status == EventUpdateStatus.refused) {
        await showCatchBottomSheet<bool>(
          context: context,
          builder: (_) => HostComposeReviewSheet(review: result),
        );
        return;
      }
      final partial = result.partial;
      showCatchNotice(
        context,
        partial
            ? '${l10n.hostPeopleComposeSent(count: result.recipientCount)} '
                  '${l10n.hostsHostInboxScreenVisiblecopySomePushAttemptsFailed}'
            : l10n.hostPeopleComposeSent(count: result.recipientCount),
        tone: partial ? CatchNoticeTone.warning : CatchNoticeTone.success,
      );
      hostWorkspaceDone(context, result);
    } on Object {
      // The mutation is watched for errors, which the screen shows.
    }
  }
}
