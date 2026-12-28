import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_details_screen.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_host_app/organizer/event_policy_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's event defaults: what every new event starts with. It
/// watches [hostEventDefaultsControllerProvider] and saves on change
/// through the manager defaults command. It opens the text and number
/// defaults in [HostEventDefaultsDetailsScreen], saved through the same
/// command, and the event policy (activity, admission, ages and
/// cancellation) in [OrganizerEventPolicyScreen].
///
/// Each save is kept on the phone before it is sent, with its exact
/// revision. One that is not confirmed (offline, or a lost answer) stays,
/// and the screen offers to send the same request again before any other
/// change, because it may already have reached Catch.
class HostEventDefaultsScreen extends ConsumerStatefulWidget {
  const HostEventDefaultsScreen({
    super.key,
    required this.organizerId,
    this.journal = const ManagerEventSetupDefaultsJournal(),
  });

  final String organizerId;

  /// Where an unconfirmed save waits; replaced in tests.
  final ManagerEventSetupDefaultsJournal journal;

  @override
  ConsumerState<HostEventDefaultsScreen> createState() =>
      _HostEventDefaultsScreenState();
}

class _HostEventDefaultsScreenState
    extends ConsumerState<HostEventDefaultsScreen> {
  ManagerEventSetupDefaultsUpdateRequest? _unresolved;

  @override
  void initState() {
    super.initState();
    unawaited(_loadUnresolved());
  }

  Future<String?> _uid() => ref.readFirstValue(uidProvider.future);

  Future<void> _loadUnresolved() async {
    try {
      final uid = await _uid();
      if (uid == null) return;
      final pending = await widget.journal.load(
        userId: uid,
        organizerId: widget.organizerId,
      );
      if (mounted) setState(() => _unresolved = pending);
    } on Object {
      // An unreadable journal leaves editing as it was; the next save
      // writes a fresh one.
    }
  }

  /// Keeps [request] on the phone, sends it, and lets it go once Catch has
  /// it. A failure leaves it for Retry.
  Future<void> _send(ManagerEventSetupDefaultsUpdateRequest request) async {
    final uid = await _uid();
    if (uid == null || !mounted) return;
    try {
      await HostEventCommands.defaultsMutation.run(ref, (tx) async {
        await widget.journal.save(userId: uid, request: request);
        if (mounted) setState(() => _unresolved = request);
        await tx
            .get(managerEventSetupDefaultsRepositoryProvider)
            .update(request);
        await widget.journal.clear(userId: uid, request: request);
      });
      if (mounted) setState(() => _unresolved = null);
    } on Object {
      // The mutation listener shows the error; the request stays for Retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizerId = widget.organizerId;
    final defaults = ref.watch(
      hostEventDefaultsControllerProvider(organizerId),
    );
    final saving = ref.watch(HostEventCommands.defaultsMutation).isPending;
    // Defaults without a currency of their own are in the organizer's market
    // currency, as a new event is. Prices read in that currency, so the page
    // waits for the organizer while it first loads instead of showing the
    // catalog's currency. If the organizer can't be read, prices fall back to
    // the catalog's currency: the defaults stay editable, and a currency the
    // organizer saved still wins.
    final organizer = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerProvider(organizerId)),
    );
    final state = organizer.isLoading
        ? const HostEventDefaultsState.loading()
        : defaults;
    final marketCurrency = organizerMarketCurrency(organizer.value);
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [HostEventCommands.defaultsMutation],
      errorContext: AppErrorContext.organizer,
    );
    // Every save is fenced on the defaults view as last read.
    void save(
      ManagerEventSetupDefaultsUpdateRequest Function(
        ManagerEventSetupDefaultsView view,
        ManagerEventSetupDefaults current,
      )
      build,
    ) {
      if (_unresolved != null) return;
      final view = catchAsyncStateFromAsyncValue(
        ref.read(managerEventSetupDefaultsViewProvider(organizerId)),
      ).value;
      final current = view?.defaults;
      if (view == null || current == null) return;
      final request = build(view, current);
      if (request.changes.isEmpty) return;
      unawaited(_send(request));
    }

    void saveDefaults(
      ManagerEventSetupPreferences Function(ManagerEventSetupPreferences) next,
    ) => save(
      (_, current) => ManagerEventSetupDefaultsUpdateRequest.forChange(
        current: current,
        requestId: hostEventRequestId(),
        next: next(current.preferences),
      ),
    );

    // The payment link is one of the organizer's collection methods: a save
    // sends them all, the others as the defaults view last read them.
    void saveCollectionMethods(OrganizerCollectionMethods next) => save(
      (view, current) =>
          ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
            current: current,
            currentMethods: view.collectionMethods,
            requestId: hostEventRequestId(),
            next: next,
          ),
    );

    final unresolved = _unresolved;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-defaults-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostEventsDefaultsTitle,
          status: l10n.hostEventsDefaultsKicker,
        ),
        body: HostEventDefaultsBody(
          state: state,
          saving: saving,
          venues: catchAsyncStateFromAsyncValue(
            ref.watch(watchOrganizerEventVenuesProvider(organizerId)),
          ).value,
          marketCurrency: marketCurrency,
          onCollection: (option) => saveDefaults(
            (preferences) => preferences.copyWith(collectionPreference: option),
          ),
          onChange: (next) => saveDefaults((_) => next),
          onRetryUpdate: unresolved == null
              ? null
              : () => unawaited(_send(unresolved)),
          onEdit: () => unawaited(
            Navigator.of(context).push(
              // page-route: in-place -- edits this screen's draft through
              // onChange, so it has no link of its own.
              MaterialPageRoute<void>(
                builder: (_) => HostEventDefaultsDetailsScreen(
                  organizerId: organizerId,
                  marketCurrency: marketCurrency,
                  marketTimeZone: organizerMarketTimeZone(organizer.value),
                  onChange: (next) => saveDefaults((_) => next),
                  onCollectionMethods: saveCollectionMethods,
                ),
              ),
            ),
          ),
          onEditPolicy: () => context.pushNamed(
            Routes.hostOrganizerEventPolicyScreen.name,
            queryParameters: {'organizerId': organizerId},
          ),
          onRetry: () => ref.invalidate(
            managerEventSetupDefaultsViewProvider(organizerId),
          ),
        ),
      ),
    );
  }
}
