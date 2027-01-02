import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/series/review_series_dates.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/organizer/host_organizer_journey_section.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/profile_edit_screen.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_host_app/today/host_today_body.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_requests_sheet.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Host app's first screen: tonight, what needs the host (including
/// everyone waiting to get into a coming event), the week and the last
/// thirty days for the selected organizer.
///
/// It resolves who is signed in and which organizer is selected, keeps a
/// minute clock, watches [hostTodayControllerProvider] and turns the body's
/// callbacks into navigation. Every read behind it is a listener or a cached
/// read that follows its own policy, so nothing here refreshes on return or
/// resume.
class HostTodayScreen extends ConsumerStatefulWidget {
  const HostTodayScreen({
    super.key,
    this.initialOrganizerId,
    this.now,
    this.openRequests = false,
  });

  final String? initialOrganizerId;

  /// Opens the requests queue once the organizer is known: the
  /// `view=requests` link (the old Audience Requests tab) lands here.
  final bool openRequests;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostTodayScreen> createState() => _HostTodayScreenState();
}

class _HostTodayScreenState extends ConsumerState<HostTodayScreen> {
  DateTime? _clockNow;
  Timer? _tick;
  bool _requestsOpened = false;
  bool _landingScheduled = false;

  /// Ends the wait on the duties read for the landing; see
  /// [CatchMotion.hostLandingReadCap].
  Timer? _landingCap;

  DateTime get _now => widget.now ?? _clockNow ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  @override
  void didUpdateWidget(HostTodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) _scheduleTick();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _landingCap?.cancel();
    super.dispose();
  }

  void _scheduleTick() {
    _tick?.cancel();
    if (widget.now != null) return;
    final clock = ref.read(appClockProvider);
    final current = clock.now();
    _clockNow = current;
    final nextMinute = DateTime(
      current.year,
      current.month,
      current.day,
      current.hour,
      current.minute + 1,
    );
    _tick = clock.timer(nextMinute.difference(current), () {
      if (!mounted) return;
      setState(_scheduleTick);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = _now;
    final uidValue = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidValue.value;
    final organizersValue = _organizers(uid);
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
    // A tab's own bar is the tab: no greeting, date or organizer, which the
    // Organizer tab's icon carries.
    final canCreate =
        organizer != null &&
        uid != null &&
        ref
            .watch(
              organizerMemberProvider(
                OrganizerTabRequest(organizer: organizer, uid: uid),
              ),
            )
            .has(OrganizerPermission.events);
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      title: l10n.hostNavigationToday,
      button: hostTabNewEvent(
        context,
        canCreate: canCreate,
        onPressed: organizer == null ? null : () => _createEvent(organizer),
      ),
    );

    final invites =
        catchAsyncStateFromAsyncValue(
          ref.watch(myProgramStaffInvitesProvider),
        ).value ??
        const <ProgramStaffInvite>[];

    final CatchData<HostTodayState>? failure;
    if (uidValue.hasError && uid == null) {
      failure = catchDataFailed(
        context,
        uidValue.error!,
        failed: l10n.hostTodayFailed,
        errorContext: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (uid == null && !uidValue.isLoading) {
      failure = CatchData.failed(
        CatchErrorState(
          icon: CatchIcons.locked,
          title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
          message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
          actions: [
            CatchButton(
              label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
              onPressed: () => hostSwitchTo(context, Routes.authScreen),
            ),
          ],
        ),
      );
    } else if (organizersValue.hasError && organizers == null) {
      failure = catchDataFailed(
        context,
        organizersValue.error!,
        failed: l10n.hostTodayFailed,
        errorContext: AppErrorContext.organizer,
        onRetry: () => hostOperableOrganizerReads(uid!).forEach(ref.invalidate),
      );
    } else {
      failure = null;
    }

    final Widget body;
    if (failure != null ||
        organizers == null ||
        (organizer == null && _routingToLanding(uid!, organizers))) {
      body = HostTodayBody(
        state: const HostTodayState.loading(),
        failure: failure,
        now: now,
        onOpenEvent: (_) {},
        onOpenAttention: (_) {},
        onOpenRequests: (_) {},
        onOpenRefunds: () {},
        onOpenAgentApprovals: () {},
        onOpenApplications: () {},
        onAction: (_) {},
        onViewEvents: () {},
        onOpenInsights: () {},
        onRetry: () {},
      );
    } else if (organizer == null) {
      body = CatchDataBody<void>(
        data: CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostsHostEventsScaffoldTitleCreateYourFirstOrganizer,
            message: l10n.hostsHostEventsScaffoldBodyCreateAOrganizerTo,
            actions: [
              CatchButton(
                label: l10n.hostsHostEventsScaffoldLabelCreateOrganizer,
                leading: CatchIcon(CatchIcons.add),
                onPressed: () =>
                    context.pushNamed(Routes.hostCreateOrganizerScreen.name),
              ),
            ],
          ),
        ),
        header: CatchStack(
          gap: CatchStackGap.section,
          children: [
            if (invites.isNotEmpty)
              StaffInvitesSection(invites: invites, onJoin: _joinProgram),
            const HostWaitingClaimsSection(),
          ],
        ),
        sample: null,
        sectionsBuilder: (_) => const [],
      );
    } else {
      final request = HostTodayRequest(
        organizerId: organizer.id,
        accountId: uid!,
        now: now,
        cityName: organizer.location,
      );
      // One for each organizer, so a failure stays with its own steps.
      final hideSetup = ref.watch(
        HostTodaySetupController.hideMutation(organizer.id),
      );
      // Agents' requests join Needs you once the session is known.
      final session = catchAsyncStateFromAsyncValue(
        ref.watch(authenticatedSessionProvider),
      ).value;
      // Only the owner makes refunds, so only the owner is reminded.
      final refunds = organizer.isOwnedBy(uid)
          ? catchAsyncStateFromAsyncValue(
              ref.watch(
                organizerRefundsControllerProvider(
                  organizer.id,
                ).select((read) => read.whenData((state) => state.refunds)),
              ),
            )
          : null;
      final state = hostTodayWithRefunds(
        hostTodayWithAgentApprovals(
          ref.watch(hostTodayControllerProvider(request)),
          session == null
              ? null
              : catchAsyncStateFromAsyncValue(
                  ref.watch(agentApprovalsProvider(session)),
                ),
        ),
        refunds,
      );
      // A team member added without a host profile is asked for the name the
      // team sees; it is never taken from their guest profile.
      final hostProfile = catchAsyncStateFromAsyncValue(
        ref.watch(watchHostProfileProvider(uid)),
      );
      final askName = hostProfile.isSettledData && hostProfile.value == null;
      if (widget.openRequests && !_requestsOpened) {
        _requestsOpened = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(
            showHostTodayRequestsSheet(context, organizerId: organizer.id),
          );
        });
      }
      body = HostTodayBody(
        failure: state.status == HostTodayStatus.error
            ? catchDataFailed(
                context,
                state.error!,
                failed: l10n.hostTodayFailed,
                errorContext: AppErrorContext.event,
                onRetry: () => ref
                    .read(hostTodayReadActionsProvider)
                    .retryHostTodayReads(request),
              )
            : null,
        state: state,
        now: now,
        onOpenEvent: (event) => _openEvent(organizer, event),
        onOpenAttention: (item) => _openAttention(organizer, item),
        onOpenRequests: (focus) => unawaited(
          showHostTodayRequestsSheet(
            context,
            organizerId: organizer.id,
            focus: focus,
          ),
        ),
        onOpenRefunds: () => context.pushNamed(
          Routes.hostOrganizerSalesScreen.name,
          queryParameters: {'organizerId': organizer.id},
        ),
        onOpenAgentApprovals: () => context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {'organizerId': organizer.id, 'tab': 'agents'},
        ),
        onOpenApplications: () => context.pushNamed(
          Routes.hostAudienceScreen.name,
          queryParameters: {'organizerId': organizer.id, 'view': 'responses'},
        ),
        onAction: (action) => _act(organizer, state, action),
        onViewEvents: () => hostSwitchTo(context, Routes.hostEventsScreen),
        onOpenInsights: () => context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {'organizerId': organizer.id, 'tab': 'insights'},
        ),
        onRetry: () =>
            ref.read(hostTodayReadActionsProvider).retryHostTodayReads(request),
        onRetryStats: () =>
            ref.read(hostTodayReadActionsProvider).retryHostTodayStats(request),
        invites: invites,
        onJoinInvite: _joinProgram,
        onAddName: askName
            ? () => unawaited(openHostProfileEditor(context, hostProfile: null))
            : null,
        setupSteps: ref.watch(
          hostTodaySetupProvider(organizer: organizer, accountId: uid),
        ),
        onSetupStep: (step) => _openSetupStep(organizer, step),
        onHideSetup: () => unawaited(_hideSetup(organizer, uid)),
        hidingSetup: hideSetup.isPending,
        hideSetupError: failedMutationError(hideSetup),
        unfinished: ref.watch(
          hostTodayUnfinishedProvider(
            organizer: organizer,
            day: DateTime(now.year, now.month, now.day),
          ),
        ),
        onOpenUnfinished: (item) => _openUnfinished(organizer, item),
      );
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-today-scroll-view'),
        topBar: topBar,
        body: body,
      ),
    );
  }

  /// The program's work page accepts the invite, then opens the job.
  void _joinProgram(ProgramStaffInvite invite) => context.pushNamed(
    Routes.hostWorkProgramScreen.name,
    pathParameters: {'programId': invite.programId},
    queryParameters: {'invite': invite.id},
  );

  void _openSetupStep(Organizer organizer, HostTodaySetupStep step) {
    switch (step) {
      case HostTodaySetupStep.people:
        context.pushNamed(
          Routes.hostAddCustomerScreen.name,
          queryParameters: {'organizerId': organizer.id},
        );
      case HostTodaySetupStep.practice:
        context.pushNamed(
          Routes.hostEventRehearsalStartScreen.name,
          pathParameters: {'organizerId': organizer.id},
          queryParameters: const {'source': 'custom'},
        );
      case HostTodaySetupStep.page:
        context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {'organizerId': organizer.id, 'tab': 'page'},
        );
    }
  }

  Future<void> _hideSetup(Organizer organizer, String uid) async {
    try {
      await HostTodaySetupController.hideMutation(organizer.id).run(
        ref,
        (tx) => tx
            .get(hostTodaySetupControllerProvider.notifier)
            .hide(
              HostTodayPreferenceScope(
                accountId: uid,
                organizerId: organizer.id,
              ),
            ),
      );
    } on Object {
      // It is said over the steps.
    }
  }

  /// Sends an account that runs no organizer to its landing, once a session:
  /// "How will you host?", or the work list when it only has duties. True
  /// while that is being decided or under way, so Today holds its loading
  /// frame instead of flashing the empty state. A failed duties read keeps
  /// the empty state.
  bool _routingToLanding(String uid, List<Organizer> organizers) {
    if (ref.watch(hostLandingRoutedProvider(uid))) return false;
    final work = catchAsyncStateFromAsyncValue(
      ref.watch(hostWorkAssignmentsProvider),
    );
    final assignments = work.value;
    if (assignments == null) {
      if (!work.isLoading) return false;
      // A read that has not answered is not a reason to hold a new host on
      // a skeleton: past the cap, Today shows its empty state.
      _landingCap ??= Timer(CatchMotion.hostLandingReadCap, () {
        if (!mounted) return;
        ref.read(hostLandingRoutedProvider(uid).notifier).markRouted();
      });
      return true;
    }
    final route = switch (hostLandingFor(
      organizers: organizers,
      work: assignments,
    )) {
      HostLanding.today => null,
      HostLanding.work => Routes.hostWorkScreen,
      HostLanding.start => Routes.hostStartScreen,
    };
    if (route == null) return false;
    if (!_landingScheduled) {
      _landingScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(hostLandingRoutedProvider(uid).notifier).markRouted();
        hostSwitchTo(context, route);
      });
    }
    return true;
  }

  CatchAsyncState<List<Organizer>> _organizers(String? uid) => uid == null
      ? const CatchAsyncState<List<Organizer>>.loading()
      : catchAsyncStateFromAsyncValue(
          ref.watch(hostOperableOrganizersProvider(uid)),
        );

  void _createEvent(Organizer organizer) => context.pushNamed(
    Routes.hostCreateEventScreen.name,
    pathParameters: {'organizerId': organizer.id},
    extra: HostCreateEventRouteArguments(initialOrganizer: organizer),
  );

  void _act(Organizer organizer, HostTodayState state, HostTodayAction action) {
    final event = state.tonight?.event;
    switch (action) {
      case HostTodayAction.openDoor when event != null:
        context.pushNamed(
          Routes.hostEventRosterScreen.name,
          pathParameters: {'organizerId': organizer.id, 'eventId': event.id},
          extra: event,
        );
      case HostTodayAction.messageGuests when event != null:
        context.pushNamed(
          Routes.hostInboxScreen.name,
          queryParameters: {'eventId': event.id},
          extra: organizer,
        );
      case HostTodayAction.liveConsole when event != null:
        _openManage(organizer, event.id, section: 'live', event: event);
      case HostTodayAction.openDoor ||
          HostTodayAction.messageGuests ||
          HostTodayAction.liveConsole:
        return;
    }
  }

  /// Opens a draft, or the contacts of a wedding, where it stopped.
  void _openUnfinished(Organizer organizer, HostTodayUnfinished item) =>
      switch (item) {
        HostTodayPhoneContacts(:final pile) => context.pushNamed(
          Routes.hostWorkPhoneImportScreen.name,
          pathParameters: {'programId': pile.programId},
        ),
        HostTodayPhoneDraft(:final draft) => _openDraft(
          organizer,
          HostCreateEventRouteArguments(
            initialOrganizer: organizer,
            initialDraft: draft,
          ),
        ),
        HostTodayEventEdit(:final edit) => unawaited(
          context.pushNamed(
            Routes.hostAppEditEventScreen.name,
            pathParameters: {
              'organizerId': organizer.id,
              'eventId': edit.eventId,
            },
          ),
        ),
        HostTodayWeeklyDates(:final seriesId, :final dates) => unawaited(
          reviewHostSeriesDates(
            context,
            organizerId: organizer.id,
            seriesId: seriesId,
            dates: dates,
          ),
        ),
        HostTodayEventDraft(:final item) => _openDraft(
          organizer,
          HostCreateEventRouteArguments(
            initialOrganizer: organizer,
            initialSavedEventId: item.eventId,
          ),
        ),
      };

  void _openDraft(
    Organizer organizer,
    HostCreateEventRouteArguments arguments,
  ) => context.pushNamed(
    Routes.hostCreateEventScreen.name,
    pathParameters: {'organizerId': organizer.id},
    extra: arguments,
  );

  void _openEvent(Organizer organizer, Event event) {
    final now = _now;
    _openManage(
      organizer,
      event.id,
      event: event,
      section: !event.startTime.isAfter(now) && event.endTime.isAfter(now)
          ? 'live'
          : 'setup',
    );
  }

  /// Opens an event in the section asked for: beside Today on a wide screen,
  /// over it on a phone.
  void _openManage(
    Organizer organizer,
    String eventId, {
    required String section,
    Event? event,
  }) => hostOpensBeside(context)
      ? hostSwitchTo(
          context,
          Routes.hostTodayScreen,
          query: {
            'organizerId': organizer.id,
            'eventId': eventId,
            'section': section,
          },
          extra: event,
        )
      : unawaited(
          context.pushNamed(
            Routes.hostAppEventManageScreen.name,
            pathParameters: {'organizerId': organizer.id, 'eventId': eventId},
            queryParameters: {'section': section},
            extra: event,
          ),
        );

  void _openAttention(Organizer organizer, HostAttentionItem item) {
    final destination = item.destination;
    switch (destination.route) {
      case HostAttentionDestinationRoute.hostEventManage:
        final eventId = destination.eventId ?? item.eventId;
        if (eventId == null) return;
        _openManage(
          organizer,
          eventId,
          section: destination.section ?? 'setup',
        );
      case HostAttentionDestinationRoute.hostApplications:
        final applicationId = destination.applicationId;
        context.pushNamed(
          applicationId == null
              ? Routes.hostAudienceScreen.name
              : Routes.hostApplicationDetailScreen.name,
          pathParameters: {'applicationId': ?applicationId},
          queryParameters: {
            'organizerId': organizer.id,
            if (applicationId == null) 'view': 'responses',
            'formId': ?destination.formId,
          },
        );
      case HostAttentionDestinationRoute.hostOrganizerPayments:
        context.pushNamed(
          Routes.hostOrganizerPaymentsScreen.name,
          queryParameters: {'organizerId': organizer.id},
        );
      case HostAttentionDestinationRoute.hostAudienceForms:
        final formId = destination.formId;
        if (destination.section == 'automations') {
          context.pushNamed(
            formId == null
                ? Routes.hostAudienceAutomationsScreen.name
                : Routes.hostFormAutomationsScreen.name,
            pathParameters: {'formId': ?formId},
            queryParameters: {'organizerId': organizer.id},
          );
          return;
        }
        if (destination.section == 'responses') {
          context.pushNamed(
            Routes.hostAudienceScreen.name,
            queryParameters: {
              'organizerId': organizer.id,
              'view': 'responses',
              'formId': ?formId,
            },
          );
        } else {
          hostSwitchTo(
            context,
            Routes.hostAudienceScreen,
            query: {
              'organizerId': organizer.id,
              'view': 'forms',
              'formId': ?formId,
            },
          );
        }
      case HostAttentionDestinationRoute.hostInbox:
        final threadId = destination.threadId;
        if (threadId == null) {
          hostSwitchTo(
            context,
            Routes.hostInboxScreen,
            query: {'organizerId': organizer.id},
          );
        } else {
          openHostConversation(
            context,
            organizerId: organizer.id,
            threadId: threadId,
            beside: hostOpensBeside(context),
          );
        }
      case HostAttentionDestinationRoute.hostDressRehearsal:
        context.pushNamed(
          Routes.hostEventRehearsalStartScreen.name,
          pathParameters: {'organizerId': organizer.id},
          queryParameters: const {'source': 'custom'},
        );
      case HostAttentionDestinationRoute.hostEvents:
        hostSwitchTo(context, Routes.hostEventsScreen);
      case HostAttentionDestinationRoute.hostProgramWork:
        // Program-scoped items carry the program id as the source prefix.
        final programId = item.sourceId.split(':').first;
        if (programId.isEmpty) return;
        context.pushNamed(
          Routes.hostWorkProgramScreen.name,
          pathParameters: {'programId': programId},
        );
    }
  }
}
