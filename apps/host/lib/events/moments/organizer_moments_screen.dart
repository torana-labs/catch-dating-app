import 'dart:async';

import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/create/private_event_draft_restore.dart';
import 'package:catch_host_app/events/moments/moment_choices.dart';
import 'package:catch_host_app/events/moments/moment_notifications.dart';
import 'package:catch_host_app/events/moments/moment_staff_duties.dart';
import 'package:catch_host_app/events/moments/organizer_moments_controller.dart';
import 'package:catch_host_app/live/widgets/host_day_time_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'organizer_moment_edit_screen.dart';
part 'organizer_moment_edit_values.dart';

/// Moments for one event or program scope: the organizer's send rules with
/// their approve-the-rule-once lifecycle (draft → armed → paused/done).
class OrganizerMomentsScreen extends ConsumerStatefulWidget {
  const OrganizerMomentsScreen({
    super.key,
    required this.scope,
    this.scopeTitle,
  });

  final OrganizerMomentScope scope;
  final String? scopeTitle;

  @override
  ConsumerState<OrganizerMomentsScreen> createState() =>
      _OrganizerMomentsScreenState();
}

enum _MomentCommand { arm, pause, resume, run, edit }

class _OrganizerMomentsScreenState
    extends ConsumerState<OrganizerMomentsScreen> {
  bool _editing = false;
  OrganizerMoment? _selected;

  /// The moment whose last command did not go through, and why.
  (String, Object)? _actionError;

  /// The messages on their way to people now.
  final _sending = <String>{};

  /// One key per send whose answer never came, so that trying again can't send
  /// it twice. It outlives the page: a host goes back and tries again.
  static final _unanswered = <String, String>{};

  OrganizerMomentsControllerProvider get _provider =>
      organizerMomentsControllerProvider(widget.scope);

  void _startEdit(OrganizerMoment? moment) => setState(() {
    _actionError = null;
    _selected = moment;
    _editing = true;
  });

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return OrganizerMomentEditScreen(
        scope: widget.scope,
        initialMoment: _selected,
        onCancel: () => setState(() => _editing = false),
        onSaved: () => setState(() {
          _editing = false;
          // What it says now has not been sent.
          _unanswered.remove(_selected?.momentId);
        }),
      );
    }
    final l = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-moments-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          kicker: widget.scopeTitle,
          title: l.hostMomentsTitle,
          back: const CatchTopBarBack(),
          button: CatchTopBarAction(
            key: const ValueKey('moment-create'),
            label: l.hostMomentsNew,
            icon: CatchIcons.add,
            // The whole name of the event stays beside it on a phone.
            compact: CatchTopBarActionMode.icon,
            onPressed: () => _startEdit(null),
          ),
        ),
        body: CatchAsyncBody<OrganizerMomentsState>(
          value: ref.watch(_provider),
          sample: OrganizerMomentsState(moments: _sampleMoments(widget.scope)),
          failed: l.hostMomentsFailed,
          errorContext: AppErrorContext.event,
          onRetry: () => ref.invalidate(_provider),
          lane: CatchPageBodySize.reading,
          emptyBuilder: (state) => state.moments.isEmpty
              ? CatchEmptyState(
                  icon: CatchIcons.notifications,
                  title: l.hostMomentsEmptyTitle,
                  message: l.hostMomentsEmptyBody,
                  actions: [
                    CatchButton(
                      key: const ValueKey('moment-create-first'),
                      label: l.hostMomentsNew,
                      onPressed: () => _startEdit(null),
                    ),
                  ],
                )
              : null,
          sectionsBuilder: (state) => [
            CatchSection(
              children: [
                for (final moment in state.moments) ...[
                  if (_actionError case (
                    final id,
                    final error,
                  ) when id == moment.momentId)
                    CatchLocalizedErrorBanner(error),
                  if (!moment.canRevise)
                    CatchFactRow(
                      key: ValueKey('moment-${moment.momentId}'),
                      label: moment.name,
                      value: [
                        _momentMetadata(context, moment),
                        _momentSummary(context, moment),
                      ].join('\n'),
                    )
                  else
                    CatchLinkRow(
                      key: ValueKey('moment-${moment.momentId}'),
                      title: moment.name,
                      support: [
                        _momentMetadata(context, moment),
                        _momentSummary(context, moment),
                      ].join('\n'),
                      busy:
                          _sending.contains(moment.momentId) ||
                          state.mutatingMomentIds.contains(moment.momentId),
                      onTap: () => unawaited(_open(moment)),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// What can be done with [moment]. One that can only be edited opens at once.
  Future<void> _open(OrganizerMoment moment) async {
    if (_sending.contains(moment.momentId)) return;
    final l = context.l10n;
    final commands = [
      if (moment.canArm) (_MomentCommand.arm, l.hostMomentArm),
      if (moment.canRun) (_MomentCommand.run, l.hostMomentRun),
      if (moment.canPause) (_MomentCommand.pause, l.hostMomentPause),
      if (moment.canResume) (_MomentCommand.resume, l.hostMomentResume),
    ];
    if (commands.isEmpty) return _startEdit(moment);
    final command = await showCatchBottomSheet<_MomentCommand>(
      context: context,
      builder: (sheetContext) => CatchSheet.sections(
        [
          CatchSection(
            children: [
              for (final (command, label) in commands)
                CatchLinkRow(
                  key: ValueKey('moment-${command.name}'),
                  title: label,
                  onTap: () => Navigator.of(sheetContext).pop(command),
                ),
            ],
          ),
        ],
        title: moment.name,
        subtitle: _momentSummary(context, moment),
        primary: moment.canRevise
            ? CatchDockAction(
                key: const ValueKey('moment-edit'),
                label: l.hostMomentEdit,
                onPressed: () =>
                    Navigator.of(sheetContext).pop(_MomentCommand.edit),
              )
            : null,
      ),
    );
    if (command != null && mounted) await _run(command, moment);
  }

  Future<void> _run(_MomentCommand command, OrganizerMoment moment) async {
    if (command == _MomentCommand.edit) {
      _startEdit(moment);
      return;
    }
    final controller = ref.read(_provider.notifier);
    setState(() => _actionError = null);
    try {
      switch (command) {
        case _MomentCommand.arm:
          await controller.arm(moment.momentId);
        case _MomentCommand.pause:
          await controller.pause(moment.momentId);
        case _MomentCommand.resume:
          await controller.resume(moment.momentId);
        case _MomentCommand.run:
          await _send(moment);
        case _MomentCommand.edit:
          break;
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _actionError = (moment.momentId, writeFailure(error)));
      }
    }
  }

  /// Sends [moment] now, once, and says that it is on its way.
  Future<void> _send(OrganizerMoment moment) async {
    final id = moment.momentId;
    final sent = context.l10n.hostMomentRunDone(name: moment.name);
    setState(() => _sending.add(id));
    try {
      await ref
          .read(_provider.notifier)
          .run(
            id,
            requestKey: _unanswered[id] ??=
                'moment_run_${DateTime.now().microsecondsSinceEpoch}',
          );
      _unanswered.remove(id);
      if (mounted) showCatchNotice(context, sent);
    } on Object catch (error) {
      // The server said no, so the next try is a send of its own.
      if (isBackendCommandRefusal(error)) _unanswered.remove(id);
      rethrow;
    } finally {
      if (mounted) setState(() => _sending.remove(id));
    }
  }

  String _momentMetadata(BuildContext context, OrganizerMoment moment) {
    final l = context.l10n;
    return [
      _momentStatusLabel(l, moment.status),
      _momentSenseLabel(l, moment.sense),
      if (moment.origin == OrganizerMomentOrigin.systemDefault)
        l.hostMomentOriginDefault,
    ].join(' · ');
  }

  String _momentSummary(BuildContext context, OrganizerMoment moment) {
    final l = context.l10n;
    return [
      _initiationSummary(context, moment.initiation, widget.scope.kind),
      // Who of the guests, so that a host sees it before sending.
      if (moment.audience.kind == OrganizerMomentAudienceKind.eventParticipants)
        MomentGuests.of(moment.audience.statuses).label(l)
      else
        _audienceLabel(l, moment.audience.kind),
      _actionLabel(l, moment.action.kind),
    ].join(' · ');
  }
}

/// Moments of the usual shape, drawn grey while the list loads.
List<OrganizerMoment> _sampleMoments(OrganizerMomentScope scope) => [
  for (var index = 0; index < 4; index++)
    OrganizerMoment.fromCallableData({
      'momentId': 'loading-$index',
      'scope': scope.toJson(),
      'name': CatchSkeleton.sampleRecordTitle,
      'initiation': const {'kind': 'manual'},
      'sense': 'audience',
      'audience': const {
        'kind': 'eventParticipants',
        'statuses': ['signedUp'],
      },
      'action': const {
        'kind': 'push',
        'notificationType': 'eventReminder',
        'preferenceKey': 'matches',
      },
      'status': 'draft',
      'origin': 'organizer',
      'revision': 1,
    }),
];

String _momentStatusLabel(AppLocalizations l, OrganizerMomentStatus status) =>
    switch (status) {
      OrganizerMomentStatus.draft => l.hostMomentStatusDraft,
      OrganizerMomentStatus.armed => l.hostMomentStatusArmed,
      OrganizerMomentStatus.paused => l.hostMomentStatusPaused,
      OrganizerMomentStatus.done => l.sharedStatusDone,
    };

String _momentSenseLabel(AppLocalizations l, OrganizerMomentSense sense) =>
    switch (sense) {
      OrganizerMomentSense.individual => l.hostMomentSenseIndividual,
      OrganizerMomentSense.audience => l.hostMomentSenseAudience,
    };

String _initiationLabel(
  AppLocalizations l,
  OrganizerMomentInitiationKind kind,
) => switch (kind) {
  OrganizerMomentInitiationKind.manual => l.hostMomentKindManual,
  OrganizerMomentInitiationKind.scheduled => l.hostMomentKindScheduled,
  OrganizerMomentInitiationKind.anchored => l.hostMomentKindAnchored,
  OrganizerMomentInitiationKind.triggered => l.hostMomentKindTriggered,
};

String _initiationSummary(
  BuildContext context,
  OrganizerMomentInitiation initiation,
  OrganizerMomentScopeKind scope,
) => switch (initiation.kind) {
  OrganizerMomentInitiationKind.manual =>
    context.l10n.hostMomentInitiationManual,
  OrganizerMomentInitiationKind.scheduled =>
    context.l10n.hostMomentInitiationScheduled(
      time: initiation.atMillis == null
          ? '—'
          : AppTimeFormatters.dateTime(
              DateTime.fromMillisecondsSinceEpoch(initiation.atMillis!),
            ),
    ),
  OrganizerMomentInitiationKind.anchored => [
    _anchorLabel(context.l10n, initiation.anchorKind, scope),
    ?_offsetSummary(context, initiation.offsetMinutes ?? 0),
  ].join(', '),
  OrganizerMomentInitiationKind.triggered => _triggerLabel(
    context.l10n,
    initiation.triggerKind,
  ),
};

/// How long before or after something a message goes, in minutes.
const _leads = [
  ...[-10080, -4320, -2880, -1440, -360, -180, -120, -60, -30, 0],
  ...[30, 60, 180, 1440],
];

/// "30 min before"; nothing when it goes out at that very time.
String? _offsetSummary(BuildContext context, int offset) {
  final length = CatchCopyScope.of(context).duration(offset.abs());
  if (offset < 0) return context.l10n.hostMomentOffsetBefore(length: length);
  if (offset > 0) return context.l10n.hostMomentOffsetAfter(length: length);
  return null;
}

String _anchorLabel(
  AppLocalizations l,
  OrganizerMomentAnchorKind? anchor,
  OrganizerMomentScopeKind scope,
) => switch (anchor) {
  OrganizerMomentAnchorKind.scopeStart => l.hostMomentAnchorScopeStart(
    scope: scope.name,
  ),
  OrganizerMomentAnchorKind.scopeEnd => l.hostMomentAnchorScopeEnd(
    scope: scope.name,
  ),
  OrganizerMomentAnchorKind.functionStart => l.hostMomentAnchorFunctionStart,
  OrganizerMomentAnchorKind.functionEnd => l.hostMomentAnchorFunctionEnd,
  OrganizerMomentAnchorKind.rsvpDeadline => l.hostMomentAnchorRsvpDeadline,
  OrganizerMomentAnchorKind.travelLegTime => l.hostMomentAnchorTravelLeg,
  null => '—',
};

String _triggerLabel(AppLocalizations l, OrganizerMomentTriggerKind? trigger) =>
    switch (trigger) {
      OrganizerMomentTriggerKind.lateArrivalAtHotel =>
        l.hostMomentTriggerLateArrival,
      OrganizerMomentTriggerKind.flightDisrupted =>
        l.hostMomentTriggerFlightDisrupted,
      null => '—',
    };

String _audienceLabel(AppLocalizations l, OrganizerMomentAudienceKind kind) =>
    switch (kind) {
      OrganizerMomentAudienceKind.subject => l.hostMomentAudienceSubject,
      OrganizerMomentAudienceKind.eventParticipants =>
        l.hostMomentAudienceParticipants,
      OrganizerMomentAudienceKind.functionGuests =>
        l.hostMomentAudienceFunctionGuests,
      OrganizerMomentAudienceKind.households => l.hostMomentAudienceHouseholds,
      OrganizerMomentAudienceKind.staffDuty => l.hostMomentAudienceStaffDuty,
    };

String _actionLabel(AppLocalizations l, OrganizerMomentActionKind kind) =>
    switch (kind) {
      OrganizerMomentActionKind.sendTemplate => l.hostMomentActionTemplate,
      OrganizerMomentActionKind.push => l.hostMomentActionPush,
      OrganizerMomentActionKind.staffAttention => l.hostMomentActionStaffAlert,
    };
