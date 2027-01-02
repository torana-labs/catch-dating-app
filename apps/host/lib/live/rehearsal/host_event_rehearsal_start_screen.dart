import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_entry_view_model.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_customise_sheet.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_entry_page_body.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_entry_scaffold.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_source_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HostEventRehearsalStartScreen extends ConsumerStatefulWidget {
  const HostEventRehearsalStartScreen({
    super.key,
    required this.organizerId,
    this.sourceEventId,
    this.startFromOrganizerDefaults = false,
  });
  final String organizerId;
  final String? sourceEventId;
  final bool startFromOrganizerDefaults;

  @override
  ConsumerState<HostEventRehearsalStartScreen> createState() =>
      _HostEventRehearsalStartScreenState();
}

class _HostEventRehearsalStartScreenState
    extends ConsumerState<HostEventRehearsalStartScreen> {
  EventRehearsalConfiguration? _configuration;
  bool _loadingSource = false;

  /// Why the picked event could not be copied.
  Object? _sourceError;

  @override
  Widget build(BuildContext context) {
    final provider = eventRehearsalEntryProvider(
      widget.organizerId,
      widget.sourceEventId,
    );
    final mutation = ref.watch(EventRehearsalController.createMutation);
    return CatchRoot(
      child: CatchAsyncBoundary<EventRehearsalEntryData>(
        value: ref.watch(provider),
        errorContext: AppErrorContext.event,
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) =>
            const EventRehearsalEntryStateScaffold(data: CatchData.loading()),
        errorBuilder: (context, error, _, retry) =>
            EventRehearsalEntryStateScaffold(
              data: _eventGone(error)
                  ? CatchData.empty(
                      CatchEmptyState(
                        icon: CatchIcons.noResults,
                        title: context.l10n.hostEventsMissingTitle,
                        message: context.l10n.hostEventsMissingBody,
                      ),
                    )
                  : catchDataFailed(
                      context,
                      error,
                      failed: context.l10n.hostRehearsalStartFailed,
                      errorContext: AppErrorContext.event,
                      onRetry: retry,
                    ),
            ),
        builder: (context, data) {
          final configuration =
              _configuration ??
              (widget.startFromOrganizerDefaults
                  ? EventRehearsalConfiguration.defaults(
                      organizerDefaults: data.organizerDefaults,
                    )
                  : data.initialConfiguration);
          return EventRehearsalEntryScaffold(
            configuration: configuration,
            isPending: _loadingSource || mutation.isPending,
            error: _sourceError ?? failedMutationError(mutation),
            onChooseSource: () => _chooseSource(data, configuration),
            onChooseScenario: () => _chooseScenario(configuration),
            onCustomise: () => _customise(configuration),
            onStart: () => _start(configuration),
          );
        },
      ),
    );
  }

  /// The event to practice was deleted, or it is someone else's.
  bool _eventGone(Object error) =>
      widget.sourceEventId != null &&
      (error is DocumentNotFoundException || error is PermissionException);

  Future<void> _chooseSource(
    EventRehearsalEntryData data,
    EventRehearsalConfiguration current,
  ) async {
    final source = await showCatchBottomSheet<EventRehearsalSourceChoice>(
      context: context,
      builder: (_) => EventRehearsalSourceSheet(
        events: data.events,
        configuration: current,
      ),
    );
    if (source == null || !mounted) return;
    EventRehearsalController.createMutation.reset(ref);
    setState(() => _sourceError = null);
    if (source.eventId == current.sourceEvent?.id &&
        source.activityKind == current.sampleActivityKind) {
      return;
    }
    if (source.activityKind case final kind?) {
      setState(
        () => _configuration = EventRehearsalConfiguration.defaults(
          organizerDefaults: data.organizerDefaults,
          activityKind: kind,
          scenario: current.scenario,
        ),
      );
      return;
    }
    final event = data.events.firstWhere((event) => event.id == source.eventId);
    setState(() => _loadingSource = true);
    // Listened, not refreshed: the plan is held while it loads, and a plan
    // this screen already watches is reused rather than read again.
    final planRead = ref.listenManual(
      eventRehearsalSourcePlanProvider(event.id).future,
      (_, _) {},
    );
    try {
      final plan = await planRead.read();
      if (!mounted) return;
      setState(
        () => _configuration = EventRehearsalConfiguration.defaults(
          organizerDefaults: data.organizerDefaults,
          event: event,
          plan: plan.plan,
          sourceGuestCount: plan.guestCount,
          scenario: current.scenario,
        ),
      );
    } on Object catch (error) {
      if (mounted) setState(() => _sourceError = error);
    } finally {
      planRead.close();
      if (mounted) setState(() => _loadingSource = false);
    }
  }

  Future<void> _chooseScenario(EventRehearsalConfiguration current) async {
    final scenario = await showCatchSelectionSheet<EventRehearsalScenario>(
      context: context,
      title: context.l10n.hostEventRehearsalScenario,
      value: current.scenario,
      items: [
        for (final scenario in EventRehearsalScenario.values)
          CatchSelectionMenuItem(
            value: scenario,
            label: eventRehearsalScenarioTitle(context.l10n, scenario),
            sublabel: eventRehearsalScenarioBody(context.l10n, scenario),
          ),
      ],
    );
    if (scenario != null && mounted) {
      setState(() => _configuration = current.changeScenario(scenario));
    }
  }

  Future<void> _customise(EventRehearsalConfiguration current) async {
    final updated = await showCatchBottomSheet<EventRehearsalConfiguration>(
      context: context,
      builder: (_) => EventRehearsalCustomiseSheet(configuration: current),
    );
    if (updated != null && mounted) setState(() => _configuration = updated);
  }

  Future<void> _start(EventRehearsalConfiguration configuration) async {
    setState(() => _sourceError = null);
    final setup = eventRehearsalConfigurationSetup(context.l10n, configuration);
    late final EventRehearsalCreated created;
    try {
      created = await EventRehearsalController.createMutation.run(
        ref,
        (tx) => tx
            .get(eventRehearsalControllerProvider.notifier)
            .create(
              organizerId: widget.organizerId,
              sourceEventId: configuration.sourceEvent?.id,
              scenario: configuration.scenario,
              actorCount: configuration.actorCount,
              setup: setup,
              guestSource: configuration.useSimulatedGuests
                  ? 'simulated'
                  : 'event',
              startImmediately: true,
            ),
      );
    } on Object {
      return;
    }
    if (!mounted) return;
    context.pushReplacementNamed(
      Routes.hostEventRehearsalScreen.name,
      pathParameters: {
        'organizerId': widget.organizerId,
        'sessionId': created.sessionId,
      },
    );
  }
}

/// The entry route while its sources load or after they fail, under the same
/// top bar.
class EventRehearsalEntryStateScaffold extends StatelessWidget {
  const EventRehearsalEntryStateScaffold({super.key, required this.data});

  final CatchData<EventRehearsalConfiguration> data;

  static final _sample = EventRehearsalConfiguration.defaults(
    organizerDefaults: const OrganizerHostDefaults(),
  );

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: context.l10n.hostEventRehearsalTitle,
        back: const CatchTopBarBack(),
      ),
      body: CatchDataBody<EventRehearsalConfiguration>(
        data: data,
        sample: _sample,
        lane: CatchPageBodySize.reading,
        sectionsBuilder: (configuration) => [
          EventRehearsalEntryPageBody(
            configuration: configuration,
            onChooseSource: () {},
            onChooseScenario: () {},
            onCustomise: () {},
          ),
        ],
      ),
    ),
  );
}
