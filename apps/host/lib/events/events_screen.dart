import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/events_body.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_menu.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Host app's Events tab: every coming event, the drafts still being
/// set up and the events that are over, for the selected organizer.
///
/// It is one [CatchViewScreen]: Upcoming and Past switch in place under
/// one header, and the view lives in the link (`?view=`). It resolves
/// who is signed in and which organizer is selected, watches
/// [hostEventsControllerProvider] and turns the body's callbacks into
/// navigation: an event opens its workspace, a draft opens creation where it
/// stopped, New event opens creation. Drafts and past events are read again when
/// either returns.
class HostEventsTabScreen extends ConsumerStatefulWidget {
  const HostEventsTabScreen({
    super.key,
    this.initialOrganizerId,
    this.view = HostEventsView.upcoming,
    this.now,
  });

  final String? initialOrganizerId;

  /// The view the link names.
  final HostEventsView view;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  ConsumerState<HostEventsTabScreen> createState() =>
      _HostEventsTabScreenState();
}

class _HostEventsTabScreenState extends ConsumerState<HostEventsTabScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = widget.now ?? DateTime.now();
    final uidValue = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidValue.value;
    final organizersValue = uid == null
        ? const CatchAsyncState<List<Organizer>>.loading()
        : catchAsyncStateFromAsyncValue(
            ref.watch(hostOperableOrganizersProvider(uid)),
          );
    final selectedId = uid == null
        ? null
        : ref.watch(hostOrganizerSelectionProvider(uid));
    final organizers = organizersValue.value;
    final organizer = organizers == null
        ? null
        : resolveSelectedHostOrganizer(
            organizers,
            selectedOrganizerId: selectedId,
            preferredOrganizerId: selectedId == null
                ? widget.initialOrganizerId
                : null,
          );

    final member = organizer == null || uid == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: uid),
            ),
          );
    final canChange = member?.has(OrganizerPermission.events) ?? false;

    // Until the events can be read each view shows where it stands, under
    // the same header and switcher.
    final CatchData<void>? pending;
    HostEventsRequest? request;
    if (uidValue.isTerminalError && uid == null) {
      pending = catchDataFailed(
        context,
        uidValue.error!,
        failed: l10n.hostEventsErrorTitle,
        errorContext: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (organizersValue.isTerminalError && organizers == null) {
      pending = catchDataFailed(
        context,
        organizersValue.error!,
        failed: l10n.hostEventsErrorTitle,
        errorContext: AppErrorContext.organizer,
        onRetry: () => hostOperableOrganizerReads(uid!).forEach(ref.invalidate),
      );
    } else if (organizer == null && organizers != null) {
      pending = CatchData.empty(
        CatchEmptyState(
          icon: CatchIcons.organizer,
          title: l10n.hostEventsNoOrganizerTitle,
          message: l10n.hostEventsNoOrganizerBody,
          actions: [
            CatchButton(
              label: l10n.hostEventsCreateOrganizer,
              leading: CatchIcon(CatchIcons.add),
              onPressed: () =>
                  context.pushNamed(Routes.hostCreateOrganizerScreen.name),
            ),
          ],
        ),
      );
    } else {
      pending = null;
      request = organizer == null
          ? null
          : HostEventsRequest(organizerId: organizer.id, now: now);
    }
    final state = pending != null || request == null
        ? const HostEventsState.loading()
        : ref.watch(hostEventsControllerProvider(request));
    final ready = state.status == HostEventsStatus.ready;

    return CatchRoot(
      child: CatchViewScreen<HostEventsView>(
        key: const ValueKey<String>('host-events-screen'),
        label: l10n.hostEventsTabsLabel,
        selected: widget.view,
        onSelected: (view) {
          final organizerId = organizer?.id ?? widget.initialOrganizerId;
          switchRouteView(
            context,
            hostEventsRouteView,
            view,
            also: {'organizerId': ?organizerId},
          );
        },
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: l10n.hostEventsTitle,
          button: hostTabNewEvent(
            context,
            canCreate: canChange,
            onPressed: organizer == null
                ? null
                : () => unawaited(_create(organizer)),
          ),
          actions: [
            if (organizer != null && member?.pending == false)
              HostEventsMenu(
                key: const ValueKey<String>('host-events-menu'),
                organizerId: organizer.id,
                canChangeEvents: canChange,
              ),
          ],
        ),
        views: [
          for (final view in HostEventsView.values)
            CatchScreenView(
              value: view,
              label: switch (view) {
                HostEventsView.upcoming => l10n.hostEventsTabUpcoming,
                HostEventsView.past => l10n.hostEventsTabPast,
              },
              count: ready ? state.countFor(view, now) : null,
              body: pending != null
                  ? CatchDataBody<void>(
                      data: pending,
                      sample: null,
                      sectionsBuilder: (_) => const [],
                    )
                  : HostEventsBody(
                      state: state,
                      now: now,
                      view: view,
                      onOpenEvent: (event) {
                        if (organizer != null) {
                          unawaited(_openEvent(organizer, event));
                        }
                      },
                      onOpenDraft: (item) {
                        if (organizer != null) {
                          unawaited(
                            _create(organizer, savedEventId: item.eventId),
                          );
                        }
                      },
                      onOpenPhoneDraft: (draft) {
                        if (organizer != null) {
                          unawaited(_create(organizer, draft: draft));
                        }
                      },
                      onOpenProgram: (program) => context.pushNamed(
                        Routes.hostProgramWorkspaceScreen.name,
                        pathParameters: {'programId': program.programId},
                      ),
                      onOpenFunction: (entry) => openHostProgramPage(
                        context,
                        entry.program.programId,
                        HostProgramPage.function,
                        id: entry.function.functionId,
                      ),
                      onNewEvent: organizer == null || !canChange
                          ? null
                          : () => unawaited(_create(organizer)),
                      onNewProgram: organizer == null || !canChange
                          ? null
                          : () => context.pushNamed(
                              Routes.hostCreateProgramScreen.name,
                              pathParameters: {'organizerId': organizer.id},
                            ),
                      onRetry: () {
                        if (request != null) {
                          ref
                              .read(hostEventsReadActionsProvider)
                              .retryHostEventsReads(request);
                        }
                      },
                      onLoadMorePast: () {
                        if (request != null) {
                          unawaited(
                            ref
                                .read(hostEventsReadActionsProvider)
                                .loadMorePastEvents(request),
                          );
                        }
                      },
                    ),
            ),
        ],
      ),
    );
  }

  /// Reads drafts and past events again once the tab is shown. The pushed
  /// route's future completes as its exit starts, while this tab's
  /// listeners are still paused; reading again then would rebuild them
  /// mid-frame when they resume, so it waits for the tab to tick again.
  void _refreshHistoryWhenShown() {
    if (!mounted) return;
    if (TickerMode.getValuesNotifier(context).value.enabled) {
      ref.read(hostEventsReadActionsProvider).refreshHostEventsHistory();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _refreshHistoryWhenShown(),
    );
  }

  Future<void> _openEvent(Organizer organizer, Event event) async {
    await context.pushNamed<void>(
      Routes.hostAppEventManageScreen.name,
      pathParameters: {'organizerId': organizer.id, 'eventId': event.id},
      extra: event,
    );
    _refreshHistoryWhenShown();
  }

  Future<void> _create(
    Organizer organizer, {
    String? savedEventId,
    EventDraft? draft,
  }) async {
    await context.pushNamed<void>(
      Routes.hostCreateEventScreen.name,
      pathParameters: {'organizerId': organizer.id},
      extra: HostCreateEventRouteArguments(
        initialOrganizer: organizer,
        initialSavedEventId: savedEventId,
        initialDraft: draft,
      ),
    );
    _refreshHistoryWhenShown();
  }
}

/// Where the Events screen keeps its view: `view`, Upcoming when the link
/// names none. A switch keeps only the organizer, so an event open beside the
/// list closes.
const hostEventsRouteView = RouteView<HostEventsView>(
  key: 'view',
  values: HostEventsView.values,
  home: HostEventsView.upcoming,
  keeps: {'organizerId'},
);
