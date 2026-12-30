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
import 'package:catch_host_app/events/roster/host_luma_connection_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_host_app/events/roster/host_roster_import_copy.dart';
import 'package:catch_host_app/events/roster/host_roster_intake_review_sheet.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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

class HostGuestIntakeField extends StatelessWidget {
  const HostGuestIntakeField({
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
  Widget build(BuildContext context) =>
      HostOperationalRosterSection._guestIntake(
        eventId: eventId,
        organizerId: organizerId,
        bookingProvider: bookingProvider,
        suggestedRevenueAmountMinor: suggestedRevenueAmountMinor,
        revenueCurrency: revenueCurrency,
      );
}

class HostGuestIntakeSettingsField extends StatelessWidget {
  const HostGuestIntakeSettingsField({
    super.key,
    required this.importing,
    required this.creatingHandoff,
    required this.providerMutationPending,
    required this.showsProviderSource,
    required this.providerSetup,
    required this.bookingProvider,
    required this.mutationError,
    required this.onOpenChanged,
    required this.onImport,
    required this.onResume,
    required this.onAddGuest,
    required this.onForward,
    required this.onRetryProvider,
    required this.onConnect,
    required this.onSync,
    required this.onDisconnect,
  });

  final bool importing;
  final bool creatingHandoff;
  final bool providerMutationPending;
  final bool showsProviderSource;
  final AsyncValue<HostProviderSetup>? providerSetup;
  final ExternalBookingProvider? bookingProvider;
  final Object? mutationError;
  final ValueChanged<bool> onOpenChanged;
  final VoidCallback onImport;
  final VoidCallback? onResume;
  final VoidCallback onAddGuest;
  final VoidCallback onForward;
  final VoidCallback onRetryProvider;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    return CatchFieldLanes.single(
      child: CatchField.control(
        copy: catchFieldCopy(context.l10n),
        key: const ValueKey<String>('host_event_guest_intake_field'),
        title: context.l10n.hostsOperationalRosterGuestIntakeTitle,
        body: context.l10n.hostsOperationalRosterGuestIntakeBody,
        contractExemption:
            'Disclosure and action surface for importing a server-owned event '
            'guest list; the field itself does not persist a scalar value.',
        icon: CatchIcons.people,
        onOpenChanged: onOpenChanged,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: CatchSpacing.s2,
              runSpacing: CatchSpacing.s2,
              children: [
                CatchButton(
                  label: context.l10n.hostsOperationalRosterImport,
                  onPressed: importing ? null : onImport,
                  status: (importing)
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  variant: CatchButtonVariant.secondary,
                  leading: CatchIcon(CatchIcons.upload),
                ),
                if (onResume != null)
                  CatchButton(
                    key: const ValueKey<String>('host-roster-intake-resume'),
                    label: context.l10n.hostsOperationalRosterIntakeResume,
                    onPressed: importing ? null : onResume,
                    variant: CatchButtonVariant.secondary,
                    leading: CatchIcon(CatchIcons.refresh),
                  ),
                CatchButton(
                  label: context.l10n.hostsOperationalRosterAddGuest,
                  onPressed: importing ? null : onAddGuest,
                  variant: CatchButtonVariant.quiet,
                  leading: CatchIcon(CatchIcons.addPerson),
                ),
                CatchButton(
                  label: context.l10n.hostsOperationalRosterForwardCsv,
                  onPressed: importing || creatingHandoff ? null : onForward,
                  status: (creatingHandoff)
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  variant: CatchButtonVariant.quiet,
                  leading: CatchIcon(CatchIcons.handle),
                ),
              ],
            ),
            if (mutationError case final error?) ...[
              gapH12,
              CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
            ],
            if (showsProviderSource) ...[
              gapH20,
              CatchText(
                context.l10n.hostsOperationalRosterProviderTitle,
                variant: CatchTextVariant.sectionTitle,
              ),
              gapH4,
              CatchText(
                context.l10n.hostsOperationalRosterProviderBody(
                  provider: _providerDisplayName(context, bookingProvider!),
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              gapH12,
              HostBookingProviderSection(
                value: providerSetup,
                provider: bookingProvider!,
                mutationPending: providerMutationPending,
                allowChanges: true,
                onRetry: onRetryProvider,
                onConnect: onConnect,
                onSync: onSync,
                onDisconnect: onDisconnect,
                onImport: onImport,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The working half of [HostGuestIntakeField]: it runs the imports, the
/// connected provider and the hand-off the field shows.
class HostOperationalRosterSection extends ConsumerStatefulWidget {
  const HostOperationalRosterSection._guestIntake({
    required this.eventId,
    required this.organizerId,
    required this.bookingProvider,
    required this.suggestedRevenueAmountMinor,
    required this.revenueCurrency,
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

  var _importing = false;
  var _importGeneration = 0;
  final _rosterIntakeScopeRevision = ValueNotifier<int>(0);
  var _creatingHandoff = false;
  var _providerSetupRequested = false;
  var _providerMutationPending = false;
  String? _providerSyncOperationId;
  Object? _mutationError;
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
      _importing = false;
      _mutationError = null;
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
  Widget build(BuildContext context) {
    return HostGuestIntakeSettingsField(
      importing: _importing,
      creatingHandoff: _creatingHandoff,
      providerMutationPending: _providerMutationPending,
      showsProviderSource: _showsProviderSource,
      providerSetup: _watchProviderSetup(),
      bookingProvider: widget.bookingProvider,
      mutationError: _mutationError,
      onOpenChanged: (open) {
        if (open) unawaited(_loadRosterIntakeDraft());
        if (open && _showsProviderSource) _openProviderSetup();
      },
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CatchBadge.functional(
          label: context.l10n.hostsOperationalRosterClaimsPending(
            count: claims.length,
          ),
          tone: CatchBadgeTone.warning,
        ),
        gapH8,
        if (CatchFilled.of(claims) case final claims?)
          CatchSection(
            children: [
              for (final indexed in claims.indexed)
                CatchIndexRow(
                  key: ValueKey('runtime-claim-${indexed.$2.uid}'),
                  leading: CatchAvatar.system(
                    size: CatchAvatarSize.md,
                    name: indexed.$2.displayName,
                  ),
                  title: indexed.$2.displayName,
                  subtitle: context.l10n.hostsOperationalRosterClaimPhone(
                    phoneLastFour: indexed.$2.phoneLastFour,
                  ),
                  meta: context.l10n.hostsOperationalRosterClaimContext,
                  end: const CatchRowEnd.none(),
                  onTap: null,
                  footer: HostRuntimeClaimRow(
                    claim: indexed.$2,
                    attendeesById: attendeesById,
                    pending: pendingUid == indexed.$2.uid,
                    enabled: pendingUid == null,
                    onApprove: (id) => onApprove(indexed.$2, id),
                    onReject: () => onReject(indexed.$2),
                  ),
                ),
            ],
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
  final bool enabled;
  final ValueChanged<String> onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final status = pending ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    final ready = enabled && !pending;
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
            onPressed: ready ? () => onApprove(candidates.single) : null,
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
              onPressed: ready && candidates.isNotEmpty
                  ? controller.open
                  : null,
            ),
          ),
        CatchButton(
          label: context.l10n.hostsOperationalRosterClaimReject,
          variant: CatchButtonVariant.quiet,
          size: CatchButtonSize.sm,
          onPressed: ready ? onReject : null,
        ),
      ],
    );
  }
}
