import 'dart:async';

import 'package:catch_dating_app/contexts/programmes/data/program_planner_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_setup_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_snapshot_reader.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_work_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/phone_import_access.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programmes/planner/programme_body.dart';
import 'package:catch_host_app/programmes/planner/programme_commands.dart';
import 'package:catch_host_app/programmes/planner/programme_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_guest_commands.dart';
import 'package:catch_host_app/programmes/planner/programme_guests_view_body.dart';
import 'package:catch_host_app/programmes/planner/programme_planner_commands_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_routes.dart';
import 'package:catch_host_app/programmes/planner/programme_state.dart';
import 'package:catch_host_app/programmes/planner/programme_team_body.dart';
import 'package:catch_host_app/programmes/planner/programme_team_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_travel_body.dart';
import 'package:catch_host_app/programmes/planner/programme_travel_controller.dart';
import 'package:catch_host_app/programmes/planner/widgets/programme_answers_sheet.dart';
import 'package:catch_host_app/programmes/planner/widgets/programme_invite_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The programme workspace (RbHostProgram): one [CatchViewScreen] whose
/// Schedule, Guests, Travel and Team views switch in place under one header.
///
/// The view lives in the route's `view` query ([hostProgrammeRouteView]), so
/// a switch never pushes a page; the old Guests and Team routes redirect
/// here. Drill-downs (a function, a household, the setup pages) still push.
///
/// It watches [hostProgrammeControllerProvider]. Once Guests has been shown
/// it also reads the groups and households and, for a live wedding, the
/// planner's work access (`getProgramWorkAccess`): when a fresh read says
/// this manager may import phone contacts, Guests offers Choose phone
/// contacts, which opens the guarded phone import route. Share with the
/// family mints the family's view-only link (`/family/<token>`) and hands it
/// to the share sheet. Add a guest, the guest groups and the answers of a
/// guest with no household write through the shared guest commands. Team's
/// Invite runs `inviteProgramStaff` with one job for up to 14 days (or to
/// the day after the programme). An archived programme reads only.
class HostProgrammeScreen extends ConsumerStatefulWidget {
  const HostProgrammeScreen({
    super.key,
    required this.programId,
    this.view = HostProgrammeView.schedule,
    this.filter = HostProgrammeGuestFilter.all,
  });

  final String programId;
  final HostProgrammeView view;

  /// Guests' filter as the route names it; `noReply` opens on the
  /// households still to reply.
  final HostProgrammeGuestFilter filter;

  @override
  ConsumerState<HostProgrammeScreen> createState() =>
      _HostProgrammeScreenState();
}

class _HostProgrammeScreenState extends ConsumerState<HostProgrammeScreen> {
  late HostProgrammeGuestFilter _filter = widget.filter;

  /// Guests reads its lists and work access only once it has been shown.
  late bool _guestsShown = widget.view == HostProgrammeView.guests;

  String get _programId => widget.programId;

  @override
  void didUpdateWidget(covariant HostProgrammeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view == HostProgrammeView.guests) _guestsShown = true;
    // A link that names a filter (the Schedule's "still to reply") sets it;
    // a switch drops the query but keeps the filter picked.
    if (widget.filter != oldWidget.filter &&
        widget.filter != HostProgrammeGuestFilter.all) {
      _filter = widget.filter;
    }
  }

  bool _wedding(OrganizerProgramSettings? program) =>
      program != null &&
      program.kind == ProgramKind.wedding &&
      program.status != ProgramStatus.archived;

  HostProgrammeGuestsReads _watchGuests(HostProgrammeState state) {
    final program = state.program;
    final access = _wedding(program)
        ? ref.watch(programWorkEntryProvider(_programId, null))
        : null;
    final page = state.guests;
    return HostProgrammeGuestsReads(
      groups:
          ref.watch(programGuestGroupListProvider(_programId)).value ??
          page?.groups ??
          const <ProgramGuestGroupRow>[],
      households:
          ref.watch(programHouseholdListProvider(_programId)).value ??
          page?.households ??
          const <ProgramHouseholdRow>[],
      phoneImport:
          access != null &&
          hostProgrammeCanImportPhoneContacts(
            access,
            program!,
            ref.watch(appClockProvider).now(),
          ),
      phoneImportFailure: switch (access) {
        AsyncValue(isLoading: false, :final error?)
            when error is! PermissionException &&
                error is! SignInRequiredException &&
                error is! DocumentNotFoundException =>
          appErrorMessage(
            error,
            l10n: context.l10n,
            context: AppErrorContext.event,
          ),
        _ => null,
      },
    );
  }

  HostProgrammeGuestsActions _guestActions(
    HostProgrammeState state,
    HostProgrammeGuestsReads reads,
  ) {
    void retryAccess() =>
        ref.invalidate(programWorkEntryProvider(_programId, null));
    return HostProgrammeGuestsActions(
      onOpenHousehold: (household) => openHostProgrammePage(
        context,
        _programId,
        HostProgrammePage.household,
        id: household.id,
      ),
      onImport: () => context.pushNamed(
        Routes.hostProgramImportScreen.name,
        pathParameters: {'programId': _programId},
      ),
      onImportContacts: () => context.pushNamed(
        Routes.hostWorkPhoneImportScreen.name,
        pathParameters: {'programId': _programId},
      ),
      onRetryAccess: retryAccess,
      onRetry: () {
        ref
            .read(hostProgrammeReadActionsProvider)
            .refresh(hostProgrammeReads(_programId));
        if (_wedding(state.program)) retryAccess();
      },
      onAddGuest: () => unawaited(
        addHostProgrammeGuest(
          context,
          programId: _programId,
          households: reads.households,
          groups: reads.groups,
        ),
      ),
      onEditGroup: (group) => unawaited(
        editHostProgrammeGroup(
          context,
          programId: _programId,
          hotels: state.detail?.hotels ?? const <ProgramHotel>[],
          group: group,
        ),
      ),
      onEditGuest: (guest) => unawaited(
        editHostProgrammeAnswers(
          context,
          programId: _programId,
          guest: guest,
          answers: [
            for (final function in state.functions)
              HostProgrammeAnswer(
                functionId: function.functionId,
                name: function.name,
                reply: state.reply(guest, function),
              ),
          ],
        ),
      ),
      onShareWithFamily: () =>
          unawaited(_shareWithFamily(state.program?.title)),
    );
  }

  Future<void> _shareWithFamily(String? title) async {
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final link = await ref
          .read(hostProgrammePlannerCommandsProvider.notifier)
          .issueWebLink(
            programId: _programId,
            kind: ProgramWebLinkKind.family,
            subjectId: _programId,
          );
      final url = AppConfig.publicSiteUrl.resolve(
        '/family/${Uri.encodeComponent(link.token)}',
      );
      // A share sheet for a screen that is gone helps nobody; the link stays
      // issued and the next send shares it again.
      if (!mounted) return;
      await ref
          .read(externalShareControllerProvider)
          .shareText(
            text: url.toString(),
            subject: l10n.hostProgrammeFamilyLinkSubject(
              programme: title ?? '',
            ),
            origin: origin,
          );
    } on Object {
      if (mounted) {
        showCatchNotice(
          context,
          l10n.hostProgrammeFamilySendFailed,
          tone: CatchNoticeTone.danger,
        );
      }
    }
  }

  Future<void> _invite(DateTime endsAt) async {
    final invite = await showCatchBottomSheet<HostProgrammeInvite>(
      context: context,
      builder: (_) => const HostProgrammeInviteSheet(),
    );
    if (invite == null || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final now = ref.read(appClockProvider).now();
    final latest = now.add(const Duration(days: 14));
    final after = endsAt.add(const Duration(days: 1));
    final expiresAt = after.isBefore(latest) && after.isAfter(now)
        ? after
        : latest;
    final ok = await runHostProgrammeCommand(
      context,
      programId: _programId,
      reason: 'invite programme staff',
      done: context.l10n.hostProgrammeTeamInvited(name: invite.name),
      run: (controller) => controller.inviteStaff(
        programId: _programId,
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
    if (ok) refreshHostProgrammeIn(container, _programId);
  }

  @override
  Widget build(BuildContext context) {
    final programId = _programId;
    return CatchRoot(
      format: CatchFormat.nightsOut,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final expanded =
              CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
          final state = ref.watch(hostProgrammeControllerProvider(programId));
          final program = state.program;
          final archived = program?.status == ProgramStatus.archived;
          final days = state.daysToGo(ref.watch(appClockProvider).now());
          final guestReads = _guestsShown ? _watchGuests(state) : null;
          final guestActions = guestReads == null
              ? null
              : _guestActions(state, guestReads);
          // Only the wide grid moves its actions into the header: Add guests
          // as the bar's button and the rest first in the More menu. A phone
          // keeps them in the list.
          final guestHeader =
              expanded &&
              widget.view == HostProgrammeView.guests &&
              guestReads != null;
          final guestItems = guestHeader
              ? HostProgrammeGuestsViewBody.headerMenuItems(
                  context,
                  state: state,
                  reads: guestReads,
                  actions: guestActions!,
                )
              : const <CatchMenuItem<Object>>[];
          return CatchViewScreen<HostProgrammeView>(
            key: const ValueKey<String>('host-programme-screen'),
            label: l10n.hostProgrammeViewsLabel,
            selected: widget.view,
            onSelected: (view) =>
                switchRouteView(context, hostProgrammeRouteView, view),
            topBar: CatchTopBar(
              variant: CatchTopBarVariant.tool,
              back: CatchTopBarBack(
                label: l10n.hostProgrammeBack,
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.goNamed(Routes.hostEventsScreen.name),
              ),
              title: program?.title,
              actions: [
                // The setup pages sit behind one More menu, after the guest
                // grid's own actions while it shows.
                CatchMenu<Object>.anchored(
                  items: [
                    ...guestItems,
                    CatchMenuItem<Object>(
                      value: HostProgrammePage.branding,
                      label: l10n.hostProgrammeBrandingTitle,
                      icon: CatchIcons.brand,
                      startsSection: guestItems.isNotEmpty,
                    ),
                    CatchMenuItem<Object>(
                      value: HostProgrammePage.photos,
                      label: l10n.hostProgrammePhotosTitle,
                      icon: CatchIcons.photos,
                    ),
                    CatchMenuItem<Object>(
                      value: HostProgrammePage.idTracker,
                      label: l10n.hostProgrammeIdsTitle,
                      icon: CatchIcons.protected,
                    ),
                  ],
                  onSelected: (value, _) {
                    if (value is HostProgrammePage) {
                      openHostProgrammePage(context, programId, value);
                    }
                  },
                  builder: (context, controller, _) => CatchIconAction(
                    key: const ValueKey<String>('host-programme-more'),
                    tooltip: l10n.hostPeopleMoreActions,
                    size: GeneratedCatchSizeTokens.controlMd,
                    onPressed: () => controller.isOpen
                        ? controller.close()
                        : controller.open(),
                    child: CatchIcon(CatchIcons.more),
                  ),
                ),
                if (days != null && days >= 0)
                  CatchBadge(label: l10n.hostProgrammeDaysToGo(count: days)),
              ],
            ),
            views: [
              CatchScreenView(
                value: HostProgrammeView.schedule,
                label: l10n.hostProgrammeViewSchedule,
                bodyScrolls: false,
                body: HostProgrammeScheduleViewBody(programId: programId),
              ),
              CatchScreenView(
                value: HostProgrammeView.guests,
                label: l10n.hostProgrammeViewGuests,
                bodyScrolls: false,
                button: expanded && guestReads != null
                    ? HostProgrammeGuestsViewBody.headerButton(
                        context,
                        actions: guestActions!,
                      )
                    : null,
                body: guestReads == null
                    ? const SizedBox.shrink()
                    : HostProgrammeGuestsViewBody(
                        state: state,
                        reads: guestReads,
                        actions: guestActions!,
                        filter: _filter,
                        onFilter: (filter) => setState(() => _filter = filter),
                      ),
              ),
              CatchScreenView(
                value: HostProgrammeView.travel,
                label: l10n.hostProgrammeViewTravel,
                bodyScrolls: false,
                body: HostProgrammeTravelViewBody(programId: programId),
              ),
              CatchScreenView(
                value: HostProgrammeView.team,
                label: l10n.hostProgrammeViewTeam,
                bodyScrolls: false,
                button: CatchTopBarButton(
                  key: const ValueKey<String>('host-programme-team-invite'),
                  label: l10n.hostProgrammeTeamInviteShort,
                  icon: CatchIcons.addPerson,
                  onPressed: program == null || archived
                      ? null
                      : () => unawaited(_invite(program.endsAt)),
                ),
                body: HostProgrammeTeamViewBody(programId: programId),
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
class HostProgrammeScheduleViewBody extends ConsumerWidget {
  const HostProgrammeScheduleViewBody({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(hostProgrammeControllerProvider(programId));
    final program = state.program;
    final days = state.daysToGo(ref.watch(appClockProvider).now());
    final messages = ref.watch(programPlannedMessagesProvider(programId));
    return HostProgrammeBody(
      state: state,
      onOpenFunction: (function) => openHostProgrammePage(
        context,
        programId,
        HostProgrammePage.function,
        id: function.functionId,
      ),
      onAddFunction: program == null
          ? null
          : () =>
                unawaited(editHostProgrammeFunction(context, program: program)),
      onWaiting: () => switchRouteView(
        context,
        hostProgrammeRouteView,
        HostProgrammeView.guests,
        also: {'filter': HostProgrammeGuestFilter.noReply.name},
      ),
      onRetry: () => ref
          .read(hostProgrammeReadActionsProvider)
          .refresh(hostProgrammeReads(programId)),
      messages: messages.value,
      onLiveBoard: days == null || days > 0
          ? null
          : () => openHostProgrammePage(
              context,
              programId,
              HostProgrammePage.liveBoard,
            ),
      onMessages: () =>
          openHostProgrammePage(context, programId, HostProgrammePage.messages),
    );
  }
}

/// The programme's Travel view (RbProgTravel), composed from the arrivals
/// roster, the transport plan and the trips.
///
/// It reads only; its rows open the pickup point, hotel and vendor setup
/// pages, Rooms, the trip ledger and the live airport desk.
class HostProgrammeTravelViewBody extends ConsumerWidget {
  const HostProgrammeTravelViewBody({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(hostProgrammeTravelControllerProvider(programId));
    final pickup = state.programme.detail?.pickupPoints.firstOrNull;
    final path = {'programId': programId};
    return HostProgrammeTravelBody(
      state: state,
      onLink: (link) => switch (link) {
        HostProgrammeTravelLink.trips => context.pushNamed(
          Routes.hostWorkTripsScreen.name,
          pathParameters: path,
        ),
        HostProgrammeTravelLink.rooms => context.pushNamed(
          Routes.hostProgramLodgingScreen.name,
          pathParameters: path,
        ),
        HostProgrammeTravelLink.addPickup => openHostProgrammePage(
          context,
          programId,
          HostProgrammePage.pickup,
        ),
        HostProgrammeTravelLink.addHotel => openHostProgrammePage(
          context,
          programId,
          HostProgrammePage.hotel,
        ),
        HostProgrammeTravelLink.addVendor => openHostProgrammePage(
          context,
          programId,
          HostProgrammePage.vendor,
        ),
      },
      onOpenPickup: (point) => openHostProgrammePage(
        context,
        programId,
        HostProgrammePage.pickup,
        id: point.pickupPointId,
      ),
      onOpenHotel: (hotel) => openHostProgrammePage(
        context,
        programId,
        HostProgrammePage.hotel,
        id: hotel.hotelId,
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
          .read(hostProgrammeReadActionsProvider)
          .refresh(hostProgrammeTravelReads(programId)),
    );
  }
}

/// The programme's Team view (RbProgTeam): everyone working the programme,
/// by job.
///
/// Remove runs `revokeProgramStaff`; the header's Invite (on the programme
/// screen) runs `inviteProgramStaff`. An archived programme reads only.
class HostProgrammeTeamViewBody extends ConsumerStatefulWidget {
  const HostProgrammeTeamViewBody({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgrammeTeamViewBody> createState() =>
      _HostProgrammeTeamViewBodyState();
}

class _HostProgrammeTeamViewBodyState
    extends ConsumerState<HostProgrammeTeamViewBody> {
  Future<void> _remove(ProgramStaffMember member) async {
    final programId = widget.programId;
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostProgrammeTeamRemoveTitle(name: member.displayName),
      message: l10n.hostProgrammeTeamRemoveBody,
      confirmLabel: l10n.hostProgrammeTeamRemove,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await runHostProgrammeCommand(
      context,
      programId: programId,
      reason: 'remove programme staff',
      run: (controller) =>
          controller.revokeStaff(programId: programId, member: member),
    );
    if (ok) refreshHostProgrammeIn(container, programId);
  }

  @override
  Widget build(BuildContext context) {
    final programId = widget.programId;
    final state = ref.watch(hostProgrammeTeamControllerProvider(programId));
    final archived = state.programme.program?.status == ProgramStatus.archived;
    return HostProgrammeTeamBody(
      state: state,
      onRemove: archived ? null : (member) => unawaited(_remove(member)),
      onRetry: () => ref
          .read(hostProgrammeReadActionsProvider)
          .refresh(hostProgrammeTeamReads(programId)),
    );
  }
}

/// Whether a fresh, uncached work-access read lets this manager import
/// phone contacts into [program]: the read must be settled (not loading or
/// refreshing), name the same programme and organizer, and pass
/// [canImportWeddingPhoneContacts]. Staff use their own Work route.
bool hostProgrammeCanImportPhoneContacts(
  AsyncValue<ProgramReadView<ProgramWorkAccess>> read,
  OrganizerProgramSettings program,
  DateTime now,
) {
  if (read.isLoading || read.hasError || !read.hasValue) return false;
  final view = read.requireValue;
  final access = view.value;
  return view.snapshotAt == null &&
      access.programId == program.programId &&
      access.organizerId == program.organizerId &&
      access.isManager &&
      canImportWeddingPhoneContacts(access, now);
}
