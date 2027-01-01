// size-exemption: the legacy roster section stays whole until its redraw splits it.
import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_audience/data/host_roster_file_parser.dart';
import 'package:catch_audience/data/host_roster_intake_draft_journal.dart';
import 'package:catch_audience/data/host_roster_intake_repository.dart';
import 'package:catch_audience/domain/guest_list_import_preview.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_runtime_claim_request.dart';
import 'package:catch_host_app/events/roster/host_booking_provider_section.dart';
import 'package:catch_host_app/events/roster/host_guest_list_columns_sheet.dart';
import 'package:catch_host_app/events/roster/host_guest_list_saved_sheet.dart';
import 'package:catch_host_app/events/roster/host_luma_connection_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_host_app/events/roster/host_roster_import_copy.dart';
import 'package:catch_host_app/events/roster/host_roster_intake_review_sheet.dart';
import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'host_manual_attendee_sheet.dart';
part 'host_operational_roster_actions.dart';
part 'host_operational_roster_support.dart';
part 'host_roster_handoff_sheet.dart';

/// What a host can start from the guest sources; one runs at a time.
enum HostGuestIntakeAction {
  importing,
  resuming,
  addingGuest,
  forwarding,
  connecting,
  syncing,
  disconnecting;

  /// Whether it changes the guest list, so another account or event ends it.
  bool get onList =>
      this == importing || this == resuming || this == addingGuest;

  /// Whether it belongs to the connected booking site, not to the list.
  bool get onBookingSite =>
      this == connecting || this == syncing || this == disconnecting;
}

/// Why an action failed, kept beside that action.
typedef HostGuestIntakeFailure = ({HostGuestIntakeAction action, Object error});

/// The ways to add guests, as rows that each open one, and the booking source
/// for an event that has one.
class HostAddGuestsSectionList extends StatelessWidget {
  const HostAddGuestsSectionList({
    super.key,
    required this.busy,
    required this.failure,
    required this.providerSetup,
    required this.bookingProvider,
    required this.onImport,
    required this.onResume,
    required this.onAddGuest,
    required this.onForward,
    required this.onRetryProvider,
    required this.onConnect,
    required this.onSync,
    required this.onDisconnect,
  });

  final HostGuestIntakeAction? busy;
  final HostGuestIntakeFailure? failure;

  /// Null when this event has no booking site.
  final AsyncValue<HostProviderSetup>? providerSetup;
  final ExternalBookingProvider? bookingProvider;
  final VoidCallback onImport;

  /// Null while no checked list waits to be saved.
  final VoidCallback? onResume;
  final VoidCallback onAddGuest;
  final VoidCallback onForward;
  final VoidCallback onRetryProvider;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failure = this.failure;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          key: const ValueKey<String>('host_event_guest_intake_field'),
          title: l10n.hostEventsSourcesAddTitle,
          footer: failure == null || failure.action.onBookingSite
              ? null
              : switch (failure.error) {
                  HostRosterImportException(:final issue) => CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: hostRosterImportIssueCopy(context, issue),
                  ),
                  final error => CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                },
          children: [
            if (onResume case final onResume?)
              CatchLinkRow(
                key: const ValueKey<String>('host-roster-intake-resume'),
                title: l10n.hostEventsSourcesResume,
                support: l10n.hostEventsSourcesResumeBody,
                icon: CatchIcons.play,
                busy: busy == HostGuestIntakeAction.resuming,
                onTap: onResume,
              ),
            CatchLinkRow(
              key: const ValueKey<String>('host-guests-import'),
              title: l10n.hostEventsSourcesImport,
              support: l10n.hostEventsSourcesImportBody,
              icon: CatchIcons.upload,
              busy: busy == HostGuestIntakeAction.importing,
              onTap: onImport,
            ),
            CatchLinkRow(
              key: const ValueKey<String>('host-guests-add-one'),
              title: l10n.hostEventsSourcesAddOne,
              support: l10n.hostEventsSourcesAddOneBody,
              icon: CatchIcons.addPerson,
              busy: busy == HostGuestIntakeAction.addingGuest,
              onTap: onAddGuest,
            ),
            CatchLinkRow(
              key: const ValueKey<String>('host-guests-forward'),
              title: l10n.hostEventsSourcesForward,
              support: l10n.hostEventsSourcesForwardBody,
              icon: CatchIcons.send,
              busy: busy == HostGuestIntakeAction.forwarding,
              onTap: onForward,
            ),
          ],
        ),
        if ((bookingProvider, providerSetup) case (
          final provider?,
          final setup?,
        ))
          HostBookingProviderSection(
            value: setup,
            provider: provider,
            busy: busy,
            error: failure != null && failure.action.onBookingSite
                ? failure.error
                : null,
            onRetry: onRetryProvider,
            onConnect: onConnect,
            onSync: onSync,
            onDisconnect: onDisconnect,
          ),
      ],
    );
  }
}

/// Runs the imports, the connected booking site and the hand-off that
/// [HostAddGuestsSectionList] shows.
class HostOperationalRosterSection extends ConsumerStatefulWidget {
  const HostOperationalRosterSection({
    super.key,
    required this.eventId,
    required this.organizerId,
    this.bookingProvider,
    this.suggestedRevenueAmountMinor,
    this.revenueCurrency = defaultCurrencyCode,
  });

  final String eventId;
  final String organizerId;
  final ExternalBookingProvider? bookingProvider;
  final int? suggestedRevenueAmountMinor;
  final String revenueCurrency;

  @override
  ConsumerState<HostOperationalRosterSection> createState() =>
      _HostOperationalRosterSectionState();
}

class _HostOperationalRosterSectionState
    extends ConsumerState<HostOperationalRosterSection> {
  void _setLocalState(VoidCallback callback) => setState(callback);

  HostGuestIntakeAction? _busy;
  HostGuestIntakeFailure? _failure;
  var _importGeneration = 0;
  final _rosterIntakeScopeRevision = ValueNotifier<int>(0);
  String? _providerSyncOperationId;
  String? _savedRosterIntakeSessionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadRosterIntakeDraft());
    });
    ref.listenManual(uidProvider, (previous, next) {
      if (previous?.asData?.value == next.asData?.value) return;
      _invalidateRosterIntakeScope();
      if (mounted) unawaited(_loadRosterIntakeDraft());
    });
  }

  void _invalidateRosterIntakeScope() {
    _importGeneration += 1;
    _rosterIntakeScopeRevision.value += 1;
    if (!mounted) return;
    _setLocalState(() {
      // The others end by themselves: only the list's own are cut off here.
      if (_busy case final busy? when busy.onList) _busy = null;
      _failure = null;
      _savedRosterIntakeSessionId = null;
    });
  }

  @override
  void didUpdateWidget(covariant HostOperationalRosterSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId ||
        oldWidget.organizerId != widget.organizerId) {
      _invalidateRosterIntakeScope();
      unawaited(_loadRosterIntakeDraft());
    }
  }

  @override
  void dispose() {
    _rosterIntakeScopeRevision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HostAddGuestsSectionList(
    busy: _busy,
    failure: _failure,
    providerSetup: _watchProviderSetup(),
    bookingProvider: widget.bookingProvider,
    onImport: () => unawaited(_pickRoster()),
    onResume: _savedRosterIntakeSessionId == null
        ? null
        : () => unawaited(_resumeRosterIntake()),
    onAddGuest: () => unawaited(_showManualGuest()),
    onForward: () => unawaited(_showRosterHandoff()),
    onRetryProvider: _retryProviderSetup,
    onConnect: () => unawaited(_connectLuma()),
    onSync: () => unawaited(_syncProvider()),
    onDisconnect: () => unawaited(_disconnectProvider()),
  );
}

class HostRuntimeClaimList extends StatelessWidget {
  const HostRuntimeClaimList({
    super.key,
    required this.claims,
    required this.attendees,
    required this.pendingUid,
    required this.onApprove,
    required this.onReject,
  });

  final List<EventRuntimeClaimRequest> claims;
  final List<EventAttendee> attendees;
  final String? pendingUid;
  final void Function(EventRuntimeClaimRequest claim, String attendeeId)
  onApprove;
  final ValueChanged<EventRuntimeClaimRequest> onReject;

  @override
  Widget build(BuildContext context) {
    final attendeesById = <String, EventAttendee>{
      for (final attendee in attendees) attendee.id: attendee,
    };
    return CatchSection(
      title: context.l10n.hostsOperationalRosterClaimsPending(
        count: claims.length,
      ),
      children: [
        for (final claim in claims)
          CatchIndexRow(
            key: ValueKey('runtime-claim-${claim.uid}'),
            leading: CatchAvatar.system(
              size: CatchAvatarSize.md,
              name: claim.displayName,
            ),
            title: claim.displayName,
            subtitle: context.l10n.hostsOperationalRosterClaimPhone(
              phoneLastFour: claim.phoneLastFour,
            ),
            end: const CatchRowEnd.none(),
            onTap: null,
            footer: HostRuntimeClaimRow(
              claim: claim,
              attendeesById: attendeesById,
              pending: pendingUid == claim.uid,
              enabled: pendingUid == null,
              onApprove: (id) => onApprove(claim, id),
              onReject: () => onReject(claim),
            ),
          ),
      ],
    );
  }
}

/// What a host can answer a waiting guest: approve or choose who they are, or
/// reject. Both sit under the guest's name.
class HostRuntimeClaimRow extends StatelessWidget {
  const HostRuntimeClaimRow({
    super.key,
    required this.claim,
    required this.attendeesById,
    required this.pending,
    required this.enabled,
    required this.onApprove,
    required this.onReject,
  });

  final EventRuntimeClaimRequest claim;
  final Map<String, EventAttendee> attendeesById;
  final bool pending;

  /// False while another answer is on its way; a tap does nothing then.
  final bool enabled;
  final ValueChanged<String> onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final status = pending ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    final candidates = claim.candidateAttendeeIds;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      wrap: true,
      children: [
        if (candidates.length == 1)
          CatchButton(
            label: context.l10n.hostsOperationalRosterClaimApprove,
            variant: CatchButtonVariant.secondary,
            size: CatchButtonSize.sm,
            status: status,
            onPressed: () {
              if (enabled) onApprove(candidates.single);
            },
          )
        else
          CatchMenu<String>.anchored(
            items: [
              for (final id in candidates)
                CatchMenuItem(
                  value: id,
                  label: attendeesById[id]?.displayName ?? id,
                  sublabel: attendeesById[id]?.phoneE164,
                ),
            ],
            onSelected: (id, _) => onApprove(id),
            builder: (context, controller, child) => CatchButton(
              label: context.l10n.hostsOperationalRosterClaimChooseGuest,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.sm,
              status: status,
              onPressed: candidates.isEmpty
                  ? null
                  : () {
                      if (enabled) controller.open();
                    },
            ),
          ),
        CatchButton(
          label: context.l10n.hostsOperationalRosterClaimReject,
          variant: CatchButtonVariant.quiet,
          size: CatchButtonSize.sm,
          onPressed: () {
            if (enabled) onReject();
          },
        ),
      ],
    );
  }
}
