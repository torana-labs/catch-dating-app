import 'dart:async';

import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/program_guests_view_body.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/program_team_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_body.dart';
import 'package:catch_host_app/programs/planner/program_travel_commands.dart';
import 'package:catch_host_app/programs/planner/program_travel_controller.dart';
import 'package:catch_host_app/programs/planner/program_web_link.dart';
import 'package:catch_host_app/programs/planner/widgets/program_invite_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The program workspace (RbHostProgram): one [CatchViewScreen] whose
/// Schedule, Guests, Travel and Team views switch in place under one header.
///
/// The view lives in the route's `view` query ([hostProgramRouteView]), so
/// a switch never pushes a page; the old Guests and Team routes redirect
/// here. Drill-downs (a function, a household, the setup pages) still push.
///
/// It watches [hostProgramControllerProvider]. Once Guests has been shown
/// it also reads the groups and households and, for a live wedding, the
/// planner's work access (`getProgramWorkAccess`): when a fresh read says
/// this manager may import phone contacts, Guests offers Choose phone
/// contacts, which opens the guarded phone import route. Share with the
/// family mints the family's view-only link (`/family/<token>`) and hands it
/// to the share sheet. Add a guest, the guest groups and the answers of a
/// guest with no household write through the shared guest commands. Team's
/// Invite runs `inviteProgramStaff` with one job for up to 14 days (or to
/// the day after the program), then opens the share sheet with how to join;
/// Team lists the person as invited until they do. An archived program reads
/// only.
class HostProgramScreen extends ConsumerStatefulWidget {
  const HostProgramScreen({
    super.key,
    required this.programId,
    this.view = HostProgramView.schedule,
    this.filter = HostProgramGuestFilter.all,
  });

  final String programId;
  final HostProgramView view;

  /// Guests' filter as the route names it; `noReply` opens on the
  /// households still to reply.
  final HostProgramGuestFilter filter;

  @override
  ConsumerState<HostProgramScreen> createState() => _HostProgramScreenState();
}

class _HostProgramScreenState extends ConsumerState<HostProgramScreen> {
  late HostProgramGuestFilter _filter = widget.filter;

  /// The schedule's "households haven't replied" opens on households.
  late HostProgramGuestLayout _layout = _layoutFor(widget.filter);

  static HostProgramGuestLayout _layoutFor(HostProgramGuestFilter filter) =>
      filter == HostProgramGuestFilter.noReply
      ? HostProgramGuestLayout.households
      : HostProgramGuestLayout.people;

  /// Guests reads its lists and work access only once it has been shown:
  /// selected, or built by the view screen as a swipe brings it in.
  late bool _guestsShown = widget.view == HostProgramView.guests;

  String get _programId => widget.programId;

  @override
  void didUpdateWidget(covariant HostProgramScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view == HostProgramView.guests) _guestsShown = true;
    // A link that names a filter (the Schedule's "still to reply") sets it;
    // a switch drops the query but keeps the filter picked.
    if (widget.filter != oldWidget.filter &&
        widget.filter != HostProgramGuestFilter.all) {
      _filter = widget.filter;
      _layout = _layoutFor(widget.filter);
    }
  }

  HostProgramGuestsReads _watchGuests(HostProgramState state) {
    final page = state.guests;
    // The guest list names only the groups its guests are in, so it never
    // stands in for this one.
    final groups = catchAsyncStateFromAsyncValue(
      ref.watch(programGuestGroupListProvider(_programId)),
    );
    return HostProgramGuestsReads(
      groups: groups.value,
      groupsError: groups.error,
      households:
          catchAsyncStateFromAsyncValue(
            ref.watch(programHouseholdListProvider(_programId)),
          ).value ??
          page?.households ??
          const <ProgramHouseholdRow>[],
    );
  }

  /// Choosing guests from this phone, offered while nobody is on the list to
  /// whoever may do it.
  VoidCallback? _pickContacts(HostProgramState state) {
    final program = state.program;
    if (program == null ||
        program.kind != ProgramKind.wedding ||
        program.status == ProgramStatus.archived ||
        !(state.guests?.guests.isEmpty ?? false)) {
      return null;
    }
    return hostProgramCanImportPhoneContacts(
          ref.watch(programWorkEntryProvider(_programId, null)),
          program,
          ref.watch(appClockProvider).now(),
        )
        ? () => context.pushNamed(
            Routes.hostWorkPhoneImportScreen.name,
            pathParameters: {'programId': _programId},
          )
        : null;
  }

  HostProgramGuestsActions _guestActions(
    HostProgramState state,
    HostProgramGuestsReads reads,
  ) {
    return HostProgramGuestsActions(
      onOpenHousehold: (household) => openHostProgramPage(
        context,
        _programId,
        HostProgramPage.household,
        id: household.id,
      ),
      onAddGuests: () => openHostProgramImport(context, _programId),
      onImportGuests: () =>
          openHostProgramImport(context, _programId, file: true),
      onPickContacts: _pickContacts(state),
      onRetryGroups: () => ref.read(hostProgramReadActionsProvider).refresh([
        programGuestGroupListProvider(_programId),
      ]),
      onRetry: () {
        ref
            .read(hostProgramReadActionsProvider)
            .refresh(hostProgramReads(_programId));
      },
      onEditGroup: (group) => unawaited(
        editHostProgramGroup(
          context,
          programId: _programId,
          hotels: state.detail?.hotels ?? const <ProgramHotel>[],
          group: group,
        ),
      ),
      onOpenGuest: (guest) => unawaited(
        openHostProgramGuest(
          context,
          programId: _programId,
          guest: guest,
          answers: hostProgramAnswers(state, guest),
          households: reads.households,
          groups:
              reads.groups ??
              state.guests?.groups ??
              const <ProgramGuestGroupRow>[],
        ),
      ),
      onNewHousehold: (suggestion) {
        final page = state.guests;
        if (page == null) return;
        unawaited(
          editHostProgramHousehold(
            context,
            programId: _programId,
            page: page,
            suggestion: suggestion,
          ),
        );
      },
    );
  }

  Future<void> _shareWithFamily(String? title) => shareHostProgramWebLink(
    context,
    programId: _programId,
    kind: ProgramWebLinkKind.family,
    subjectId: _programId,
    subject: context.l10n.hostProgramFamilyLinkSubject(program: title ?? ''),
    failed: context.l10n.hostProgramFamilySendFailed,
  );

  Future<void> _invite(OrganizerProgramSettings program) async {
    final invite = await showCatchBottomSheet<HostProgramInvite>(
      context: context,
      builder: (_) => const HostProgramInviteSheet(),
    );
    if (invite == null || !mounted) return;
    final now = ref.read(appClockProvider).now();
    final latest = now.add(const Duration(days: 14));
    final after = program.endsAt.add(const Duration(days: 1));
    final expiresAt = after.isBefore(latest) && after.isAfter(now)
        ? after
        : latest;
    final programId = _programId;
    final ok = await runHostProgramCommand(
      context,
      programId: programId,
      reason: 'invite programme staff',
      done: context.l10n.hostProgramTeamInvited(name: invite.name),
      run: (controller) => controller.inviteStaff(
        programId: programId,
        phoneNumber: invite.phone,
        displayName: invite.name,
        expiresAt: expiresAt,
        duties: [
          ProgramDutyAssignment(
            duty: invite.duty,
            pickupPointIds: const {},
            hotelIds: const {},
            functionIds: const {},
            expiresAt: expiresAt,
          ),
        ],
      ),
    );
    if (!ok || !mounted) return;
    // Nothing else tells them: the planner sends it from their own phone.
    await shareHostProgramInvite(
      context,
      programTitle: program.title,
      phone: invite.phone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final programId = _programId;
    final state = ref.watch(hostProgramControllerProvider(programId));
    return CatchRoot(
      format: programFormat(state.program),
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final expanded =
              CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
          final program = state.program;
          final archived = program?.status == ProgramStatus.archived;
          final guestReads = _guestsShown ? _watchGuests(state) : null;
          final guestActions = guestReads == null
              ? null
              : _guestActions(state, guestReads);
          return CatchViewScreen<HostProgramView>(
            key: const ValueKey<String>('host-programme-screen'),
            label: l10n.hostProgramViewsLabel,
            selected: widget.view,
            onSelected: (view) =>
                switchRouteView(context, hostProgramRouteView, view),
            topBar: CatchTopBar(
              variant: CatchTopBarVariant.tool,
              back: CatchTopBarBack(
                label: l10n.hostProgramBack,
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.goNamed(Routes.hostEventsScreen.name),
              ),
              title: program?.title ?? l10n.hostProgramKindOther,
              actions: [
                // One More menu: what the family and the caterer need, then
                // the setup pages.
                CatchMenu<Object>.anchored(
                  items: [
                    if (program != null && !archived) ...[
                      CatchMenuItem<Object>(
                        value: 'host-programme-share-family',
                        label: l10n.hostProgramShareFamily,
                        icon: CatchIcons.share,
                        onSelected: (_) =>
                            unawaited(_shareWithFamily(program.title)),
                      ),
                      CatchMenuItem<Object>(
                        value: HostProgramPage.counts,
                        label: l10n.hostProgramCountsTitle,
                        icon: CatchIcons.dining,
                      ),
                      CatchMenuItem<Object>(
                        value: HostProgramPage.details,
                        label: l10n.hostProgramDetailsTitle,
                        icon: CatchIcons.edit,
                        startsSection: true,
                      ),
                    ],
                    CatchMenuItem<Object>(
                      value: HostProgramPage.branding,
                      label: l10n.hostProgramBrandingTitle,
                      icon: CatchIcons.brand,
                    ),
                    CatchMenuItem<Object>(
                      value: HostProgramPage.photos,
                      label: l10n.hostProgramPhotosTitle,
                      icon: CatchIcons.photos,
                    ),
                    CatchMenuItem<Object>(
                      value: HostProgramPage.idTracker,
                      label: l10n.hostProgramIdsTitle,
                      icon: CatchIcons.protected,
                    ),
                  ],
                  onSelected: (value, _) {
                    if (value is HostProgramPage) {
                      openHostProgramPage(context, programId, value);
                    }
                  },
                  builder: (context, controller, _) => CatchIconAction.toolbar(
                    key: const ValueKey<String>('host-programme-more'),
                    icon: CatchIcons.more,
                    tooltip: l10n.hostPeopleMoreActions,
                    onPressed: () => controller.isOpen
                        ? controller.close()
                        : controller.open(),
                  ),
                ),
              ],
            ),
            views: [
              CatchScreenView(
                value: HostProgramView.schedule,
                label: l10n.hostProgramViewSchedule,
                body: HostProgramScheduleViewBody(programId: programId),
              ),
              CatchScreenView(
                value: HostProgramView.guests,
                label: l10n.hostProgramViewGuests,
                button: expanded && guestReads != null
                    ? HostProgramGuestsViewBody.headerButton(
                        context,
                        state: state,
                        actions: guestActions!,
                      )
                    : null,
                // The view screen builds this body the moment Guests first
                // comes into view, by a tap or under a finger mid-swipe, and
                // the reads start from there.
                body: guestReads == null
                    ? Builder(
                        builder: (context) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted || _guestsShown) return;
                            setState(() => _guestsShown = true);
                          });
                          return const SizedBox.shrink();
                        },
                      )
                    : HostProgramGuestsViewBody(
                        state: state,
                        reads: guestReads,
                        actions: guestActions!,
                        layout: _layout,
                        onLayout: (layout) => setState(() => _layout = layout),
                        filter: _filter,
                        onFilter: (filter) => setState(() => _filter = filter),
                      ),
              ),
              CatchScreenView(
                value: HostProgramView.travel,
                label: l10n.hostProgramViewTravel,
                body: HostProgramTravelViewBody(programId: programId),
              ),
              CatchScreenView(
                value: HostProgramView.team,
                label: l10n.hostProgramViewTeam,
                button: CatchTopBarButton(
                  key: const ValueKey<String>('host-programme-team-invite'),
                  label: l10n.hostProgramTeamInviteShort,
                  icon: CatchIcons.addPerson,
                  onPressed: program == null || archived
                      ? null
                      : () => unawaited(_invite(program)),
                ),
                body: HostProgramTeamViewBody(
                  programId: programId,
                  onInviteSomeone: program == null || archived
                      ? null
                      : () => unawaited(_invite(program)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The Schedule view: the spotlight, the households still to reply, the
/// functions by day and the planned messages.
///
/// It opens a function, Guests on the households still to reply, the
/// messages and the live board, and adds a function through
/// `upsertProgramFunction`.
///
/// A wedding with no functions yet is offered a starter schedule. Once used
/// it isn't offered again, so a second tap can't add the functions twice.
class HostProgramScheduleViewBody extends ConsumerStatefulWidget {
  const HostProgramScheduleViewBody({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramScheduleViewBody> createState() =>
      _HostProgramScheduleViewBodyState();
}

class _HostProgramScheduleViewBodyState
    extends ConsumerState<HostProgramScheduleViewBody> {
  bool _starterUsed = false;

  Future<void> _addStarter(OrganizerProgramSettings program) async {
    setState(() => _starterUsed = true);
    final added = await addHostProgramStarterSchedule(
      context,
      program: program,
    );
    if (!added && mounted) setState(() => _starterUsed = false);
  }

  @override
  Widget build(BuildContext context) {
    final programId = widget.programId;
    final state = ref.watch(hostProgramControllerProvider(programId));
    final program = state.program;
    final days = state.daysToGo(ref.watch(appClockProvider).now());
    final messages = catchAsyncStateFromAsyncValue(
      ref.watch(programPlannedMessagesProvider(programId)),
    );
    return HostProgramBody(
      state: state,
      daysToGo: days,
      onOpenFunction: (function) => openHostProgramPage(
        context,
        programId,
        HostProgramPage.function,
        id: function.functionId,
      ),
      onAddFunction: program == null
          ? null
          : () => unawaited(editHostProgramFunction(context, program: program)),
      onStarterSchedule:
          program == null || program.kind != ProgramKind.wedding || _starterUsed
          ? null
          : () => unawaited(_addStarter(program)),
      onWaiting: () => switchRouteView(
        context,
        hostProgramRouteView,
        HostProgramView.guests,
        also: {'filter': HostProgramGuestFilter.noReply.name},
      ),
      onRetry: () => ref
          .read(hostProgramReadActionsProvider)
          .refresh(hostProgramReads(programId)),
      messages: messages.value,
      messagesError: messages.error,
      onRetryMessages: () => ref.read(hostProgramReadActionsProvider).refresh([
        programPlannedMessagesProvider(programId),
      ]),
      onLiveBoard: days == null || days > 0
          ? null
          : () => openHostProgramPage(
              context,
              programId,
              HostProgramPage.liveBoard,
            ),
      onMessages: () =>
          openHostProgramPage(context, programId, HostProgramPage.messages),
    );
  }
}

/// The program's Travel view (RbProgTravel), composed from the arrivals
/// roster, the transport plan and the trips.
///
/// Arrivals are added and changed in a sheet, and a car company is sent its
/// run sheet; the other rows open the pickup point, hotel and vendor setup
/// pages, Rooms, the trip ledger and the live airport desk.
class HostProgramTravelViewBody extends ConsumerWidget {
  const HostProgramTravelViewBody({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(hostProgramTravelControllerProvider(programId));
    final pickup = state.program.detail?.pickupPoints.firstOrNull;
    final path = {'programId': programId};
    return HostProgramTravelBody(
      state: state,
      onLink: (link) => switch (link) {
        HostProgramTravelLink.trips => context.pushNamed(
          Routes.hostWorkTripsScreen.name,
          pathParameters: path,
        ),
        HostProgramTravelLink.rooms => context.pushNamed(
          Routes.hostProgramLodgingScreen.name,
          pathParameters: path,
        ),
        HostProgramTravelLink.addArrival => unawaited(
          addHostProgramArrivals(context, programId: programId, state: state),
        ),
        HostProgramTravelLink.addDeparture => unawaited(
          addHostProgramDepartures(context, programId: programId, state: state),
        ),
        HostProgramTravelLink.addPickup => openHostProgramPage(
          context,
          programId,
          HostProgramPage.pickup,
        ),
        HostProgramTravelLink.addHotel => openHostProgramPage(
          context,
          programId,
          HostProgramPage.hotel,
        ),
        HostProgramTravelLink.addVendor => openHostProgramPage(
          context,
          programId,
          HostProgramPage.vendor,
        ),
      },
      onOpenPickup: (point) => openHostProgramPage(
        context,
        programId,
        HostProgramPage.pickup,
        id: point.pickupPointId,
      ),
      onOpenHotel: (hotel) => openHostProgramPage(
        context,
        programId,
        HostProgramPage.hotel,
        id: hotel.hotelId,
      ),
      onOpenArrival: (journey) => unawaited(
        editHostProgramArrival(
          context,
          programId: programId,
          state: state,
          journey: journey,
        ),
      ),
      onOpenDay: (day) => unawaited(
        openHostProgramArrivalDay(
          context,
          programId: programId,
          state: state,
          day: day,
        ),
      ),
      onOpenDepartureDay: (day) => unawaited(
        openHostProgramDepartureDay(
          context,
          programId: programId,
          state: state,
          day: day,
        ),
      ),
      onOpenVendor: (vendor) => unawaited(
        openHostProgramVendor(
          context,
          programId: programId,
          program: state.program.program?.title ?? '',
          vendor: vendor,
        ),
      ),
      onOpenDesk: pickup == null
          ? null
          : () => context.pushNamed(
              Routes.hostWorkArrivalsScreen.name,
              pathParameters: {
                'programId': programId,
                'pickupPointId': pickup.pickupPointId,
              },
              queryParameters: {'station': pickup.label},
            ),
      onRetry: () => ref
          .read(hostProgramReadActionsProvider)
          .refresh(hostProgramTravelReads(programId)),
    );
  }
}

/// The program's Team view (RbProgTeam): everyone working the program,
/// by job.
///
/// Remove runs `revokeProgramStaff`; the header's Invite (on the program
/// screen) runs `inviteProgramStaff`. An archived program reads only.
class HostProgramTeamViewBody extends ConsumerStatefulWidget {
  const HostProgramTeamViewBody({
    super.key,
    required this.programId,
    this.onInviteSomeone,
  });

  final String programId;

  /// Invites somebody new; null on an archived program.
  final VoidCallback? onInviteSomeone;

  @override
  ConsumerState<HostProgramTeamViewBody> createState() =>
      _HostProgramTeamViewBodyState();
}

class _HostProgramTeamViewBodyState
    extends ConsumerState<HostProgramTeamViewBody> {
  Future<void> _remove(ProgramStaffMember member) async {
    final programId = widget.programId;
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostProgramTeamRemoveTitle(name: member.displayName),
      message: l10n.hostProgramTeamRemoveBody,
      confirmLabel: l10n.hostProgramTeamRemove,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await runHostProgramCommand(
      context,
      programId: programId,
      reason: 'remove programme staff',
      run: (controller) =>
          controller.revokeStaff(programId: programId, member: member),
    );
    if (ok) refreshHostProgramIn(container, programId);
  }

  @override
  Widget build(BuildContext context) {
    final programId = widget.programId;
    final state = ref.watch(hostProgramTeamControllerProvider(programId));
    final archived = state.program.program?.status == ProgramStatus.archived;
    return HostProgramTeamBody(
      state: state,
      onInviteSomeone: widget.onInviteSomeone,
      onRemove: archived ? null : (member) => unawaited(_remove(member)),
      onInvite: archived
          ? null
          : (invite) => unawaited(
              openHostProgramInvite(
                context,
                programId: programId,
                programTitle: state.program.program?.title ?? '',
                invite: invite,
              ),
            ),
      onRetry: () => ref
          .read(hostProgramReadActionsProvider)
          .refresh(hostProgramTeamReads(programId)),
    );
  }
}
