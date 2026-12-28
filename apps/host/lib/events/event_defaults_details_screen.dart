import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_details_body.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Edits the text and number event defaults: usual length, time zone, usual
/// venue, how long an offer holds, the offer message, the collection method,
/// currency, payment instructions and the organizer's payment link.
///
/// It watches [hostEventDefaultsControllerProvider] and the defaults save,
/// and hands each change to [onChange], or to [onCollectionMethods] for the
/// payment link. The event defaults screen that opens
/// it saves through its journaled command, so a save this phone could not
/// confirm is offered again there before any other change.
class HostEventDefaultsDetailsScreen extends ConsumerWidget {
  const HostEventDefaultsDetailsScreen({
    super.key,
    required this.organizerId,
    required this.onChange,
    required this.onCollectionMethods,
    this.marketCurrency = defaultCurrencyCode,
    this.marketTimeZone = defaultTimeZone,
  });

  final String organizerId;

  /// The organizer's market currency: the hint while no currency is saved.
  final String marketCurrency;
  final String marketTimeZone;

  /// Saves the defaults with one change; null while a save cannot be made.
  final ValueChanged<ManagerEventSetupPreferences>? onChange;

  /// Saves the organizer's collection methods with its payment link
  /// changed; null while a save cannot be made.
  final ValueChanged<OrganizerCollectionMethods>? onCollectionMethods;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(hostEventDefaultsControllerProvider(organizerId));
    final save = ref.watch(HostEventCommands.defaultsMutation);
    // A failed save waits on Event defaults for Retry; nothing else changes
    // until it goes through, so the editor says so and freezes.
    final unresolved = save.hasError;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-defaults-details-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostEventsDefaultsTitle,
          status: l10n.hostEventsDefaultsKicker,
        ),
        body: HostEventDefaultsDetailsBody(
          state: state,
          marketCurrency: marketCurrency,
          marketTimeZone: marketTimeZone,
          unresolved: unresolved,
          venues: catchAsyncStateFromAsyncValue(
            ref.watch(watchOrganizerEventVenuesProvider(organizerId)),
          ).value,
          onChange: save.isPending || unresolved ? null : onChange,
          onCollectionMethods: save.isPending || unresolved
              ? null
              : onCollectionMethods,
          onRetry: () => ref.invalidate(
            managerEventSetupDefaultsViewProvider(organizerId),
          ),
        ),
      ),
    );
  }
}
