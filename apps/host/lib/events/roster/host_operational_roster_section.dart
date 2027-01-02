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
import 'package:catch_host_app/events/roster/host_booking_provider_section.dart';
import 'package:catch_host_app/events/roster/host_guest_list_columns_sheet.dart';
import 'package:catch_host_app/events/roster/host_guest_list_saved_sheet.dart';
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
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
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

/// What a host can start from the guest sources. What changes the guest list
/// runs by itself, and the rows for the rest of it are locked meanwhile; a
/// change to the connected booking site waits for the one before it.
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

/// The page of ways to add guests, as rows that each open one, and the booking
/// source for an event that has one.
class HostAddGuestsBody extends StatelessWidget {
  const HostAddGuestsBody({
    super.key,
    this.leading = const [],
    this.trailing = const [],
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

  /// The page's sections before and after these.
  final List<Widget> leading;
  final List<Widget> trailing;
  final Set<HostGuestIntakeAction> busy;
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
    final onList = busy.where((action) => action.onList).firstOrNull;
    VoidCallback? unlessLocked(
      HostGuestIntakeAction action,
      VoidCallback run,
    ) => onList == null || onList == action ? run : null;
    return CatchPageBody.sections([
      ...leading,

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
              busy: busy.contains(HostGuestIntakeAction.resuming),
              onTap: unlessLocked(HostGuestIntakeAction.resuming, onResume),
            ),
          CatchLinkRow(
            key: const ValueKey<String>('host-guests-import'),
            title: l10n.hostEventsSourcesImport,
            support: l10n.hostEventsSourcesImportBody,
            icon: CatchIcons.upload,
            busy: busy.contains(HostGuestIntakeAction.importing),
            onTap: unlessLocked(HostGuestIntakeAction.importing, onImport),
          ),
          CatchLinkRow(
            key: const ValueKey<String>('host-guests-add-one'),
            title: l10n.hostEventsSourcesAddOne,
            support: l10n.hostEventsSourcesAddOneBody,
            icon: CatchIcons.addPerson,
            busy: busy.contains(HostGuestIntakeAction.addingGuest),
            onTap: unlessLocked(HostGuestIntakeAction.addingGuest, onAddGuest),
          ),
          CatchLinkRow(
            key: const ValueKey<String>('host-guests-forward'),
            title: l10n.hostEventsSourcesForward,
            support: l10n.hostEventsSourcesForwardBody,
            icon: CatchIcons.email,
            busy: busy.contains(HostGuestIntakeAction.forwarding),
            onTap: onForward,
          ),
        ],
      ),
      if ((bookingProvider, providerSetup) case (final provider?, final setup?))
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
      ...trailing,
    ], lane: CatchPageBodySize.reading);
  }
}

/// Runs the imports, the connected booking site and the hand-off that
/// [HostAddGuestsBody] shows.
class HostOperationalRosterBody extends ConsumerStatefulWidget {
  const HostOperationalRosterBody({
    super.key,
    this.leading = const [],
    this.trailing = const [],
    required this.eventId,
    required this.organizerId,
    this.bookingProvider,
    this.suggestedRevenueAmountMinor,
    this.revenueCurrency = defaultCurrencyCode,
  });

  /// The page's sections before and after the ways to add guests.
  final List<Widget> leading;
  final List<Widget> trailing;
  final String eventId;
  final String organizerId;
  final ExternalBookingProvider? bookingProvider;
  final int? suggestedRevenueAmountMinor;
  final String revenueCurrency;

  ({String organizerId, String eventId}) get scope =>
      (organizerId: organizerId, eventId: eventId);

  @override
  ConsumerState<HostOperationalRosterBody> createState() =>
      _HostOperationalRosterBodyState();
}

class _HostOperationalRosterBodyState
    extends ConsumerState<HostOperationalRosterBody> {
  void _setLocalState(VoidCallback callback) => setState(callback);

  final _busy = <HostGuestIntakeAction>{};
  final _bookingSiteChanges = WritesInTurn<void>();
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
      _busy.removeWhere((action) => action.onList);
      _failure = null;
      _savedRosterIntakeSessionId = null;
    });
  }

  @override
  void didUpdateWidget(covariant HostOperationalRosterBody oldWidget) {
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
  Widget build(BuildContext context) => HostAddGuestsBody(
    leading: widget.leading,
    trailing: widget.trailing,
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
