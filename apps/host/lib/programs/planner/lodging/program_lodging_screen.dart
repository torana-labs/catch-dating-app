import 'dart:async';

import 'package:catch_host_app/programs/planner/lodging/program_lodging_body.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_controller.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_membership_body.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_setup_screen.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_state.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_projection_lifetime.dart';
import 'package:catch_programmes/domain/program_lodging_board.dart';
import 'package:catch_programmes/domain/program_lodging_setup.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The stay planner: room-sharing parties placed in contracted hotel rooms
/// through `manageProgramLodging`, from a private setup to rooms published
/// to guests.
///
/// It shows one of five views. While the program has no lodging setup:
/// Set up lodging and Review social memberships. With a setup: the
/// proposal and its room board (approve, confirm each hotel, publish rooms
/// to guests, move a party, regenerate, refresh). Editing: the setup form
/// or the membership review, each closed with the top bar. When the
/// private planning access runs out: a refresh. A new account, authority
/// or source read drops any open draft.
///
/// Only a program coordinator or the owner reaches it; Rooms offers it
/// to them, and the server refuses anyone else.
class HostProgramLodgingScreen extends ConsumerStatefulWidget {
  const HostProgramLodgingScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramLodgingScreen> createState() =>
      _HostProgramLodgingScreenState();
}

/// One view of the planner. An editing view has a [title] and a [close]; the
/// others have the planner's own bar with back.
typedef _LodgingView = ({
  String? title,
  VoidCallback? close,
  Widget body,
  CatchDock? dock,
});

_LodgingView _planner(Widget body) =>
    (title: null, close: null, body: body, dock: null);

class _HostProgramLodgingScreenState
    extends ConsumerState<HostProgramLodgingScreen> {
  ProgramLodgingDraft? _editing;
  ProgramLodgingSetup? _editingSetup;
  ProgramLodgingSetup? _membershipSetup;
  ProgramLodgingMembership? _membership;
  Set<String> _membershipGroups = {};
  int _membershipEpoch = 0;

  /// The membership call that runs, or ran last, is the save.
  bool _savingMembership = false;

  /// On the page before any setup: the button pressed last opens the groups.
  bool _openingMembership = false;

  HostProgramLodgingControllerProvider get _provider =>
      hostProgramLodgingControllerProvider(widget.programId);
  HostProgramLodgingController get _controller => ref.read(_provider.notifier);

  // Bound tear-offs stay equal across busy rebuilds, so the board keeps
  // its own pending selection fence.
  Future<List<ProgramLodgingDestination>> _destinations(
    String proposalId,
    String partyId,
  ) => _controller.destinations(proposalId, partyId);
  Future<void> _move(String proposalId, String partyId, String inventoryId) =>
      _controller.move(proposalId, partyId, inventoryId);

  /// The controller shows a failed action's error and keeps its retry.
  void _action(Future<void> Function() action) {
    unawaited(() async {
      try {
        await action();
      } on Object catch (_) {}
    }());
  }

  Future<void> _openSetup() async {
    final setup = await _controller.loadSetup();
    if (!mounted) return;
    final catalog = setup.catalog;
    if (catalog == null) {
      throw const FormatException('Setup catalog is absent.');
    }
    setState(() {
      _editingSetup = setup;
      _editing = ProgramLodgingDraft(
        catalog: catalog,
        configuration: setup.configuration,
      );
    });
  }

  /// Reads everything again; while a call is on its way it changes nothing.
  void _refresh() => _action(() async => _controller.refresh());

  Future<void> _openMembership() async {
    final setup = await _controller.loadSetup();
    if (!mounted) return;
    setState(() {
      _membershipEpoch++;
      _membershipSetup = setup;
      _membership = null;
      _membershipGroups = {};
    });
  }

  Future<void> _chooseMembershipGuest(String guestId) async {
    setState(() => _savingMembership = false);
    final setup = _membershipSetup;
    final epoch = ++_membershipEpoch;
    final membership = await _controller.loadMembership(guestId);
    if (!mounted ||
        epoch != _membershipEpoch ||
        !identical(setup, _membershipSetup)) {
      return;
    }
    setState(() {
      _membership = membership;
      _membershipGroups = membership.groupIds.toSet();
    });
  }

  Future<void> _saveMembership() async {
    final membership = _membership;
    if (membership == null) return;
    setState(() => _savingMembership = true);
    await _controller.saveMembership(membership, _membershipGroups.toList());
    if (mounted) _closeMembership();
  }

  void _closeMembership() => setState(() {
    _membershipSetup = null;
    _membership = null;
    _membershipGroups = {};
    _membershipEpoch++;
  });

  void _back() => hostWorkspaceBack(context);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(ref.watch(_provider));
    // A failed or reloading read never keeps showing the older private view.
    final settled = read.isSettledData ? read.value : null;
    // One header, and one size, from the first read to the plan.
    final header = CatchPaneHeader(
      title: l10n.hostProgramLodgingTitle,
      back: CatchTopBarBack(onPressed: _back),
    );
    final (:title, :close, :body, :dock) = switch (read.error) {
      null when settled != null => _view(context, settled, header),
      final error => _planner(
        CatchDataBody<int>(
          header: header,
          data: error == null
              ? const CatchData.loading()
              : catchDataFailed(
                  context,
                  error,
                  failed: l10n.hostProgramPageErrorTitle,
                  errorContext: AppErrorContext.event,
                  onRetry: () => ref.invalidate(_provider),
                ),
          // The plan's three numbers, then its families and its rooms.
          sample: 2,
          sectionsBuilder: (sections) => [
            CatchMetricSection(
              children: [
                for (final label in [
                  l10n.hostProgramLodgingGroupsStat,
                  l10n.hostProgramRoomsTitle,
                  l10n.hostProgramRoomsWaiting,
                ])
                  CatchMetricTile.stat(label: label, value: '0'),
              ],
            ),
            for (var section = 0; section < sections; section++)
              CatchSection(
                title: l10n.hostProgramLodgingParties,
                children: const [
                  CatchPersonRow(name: CatchSkeleton.samplePersonName),
                  CatchPersonRow(name: CatchSkeleton.samplePersonName),
                ],
              ),
          ],
        ),
      ),
    };
    const key = ValueKey<String>('host-programme-lodging-screen');
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      // The board's list and rooms are panes that scroll themselves, under
      // headers of their own; the frame scrolls every other view.
      child: switch (body) {
        HostProgramLodgingSetupScreen() => body,
        _ when title == null => CatchScreen.fixed(key: key, body: body),
        _ => CatchScreen(
          key: key,
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(
              label: l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
              close: true,
              onPressed: close,
            ),
            kicker: l10n.hostProgramLodgingTitle,
            title: title,
          ),
          body: body,
          dock: dock,
        ),
      },
    );
  }

  _LodgingView _view(
    BuildContext context,
    HostProgramLodgingState view,
    CatchPaneHeader header,
  ) {
    final l10n = context.l10n;
    final expired = _planner(
      CatchPageBody.sections([
        header,
        CatchEmptyState(
          key: const ValueKey<String>('host-programme-lodging-expired'),
          icon: CatchIcons.time,
          title: l10n.hostProgramLodgingMembershipExpired,
          message: l10n.hostProgramLodgingExpiredBody,
          actions: [
            CatchButton(
              label: l10n.hostProgramLodgingRefresh,
              onPressed: view.retryAction == null ? _refresh : null,
            ),
          ],
        ),
      ]),
    );
    // A failed call says why where it was pressed.
    final error = switch (view.error) {
      final error? => appErrorMessage(
        error,
        l10n: l10n,
        context: AppErrorContext.event,
      ),
      null => null,
    };
    void close(VoidCallback leave) {
      if (!view.busy) leave();
    }

    final active = ref.watch(
      programProjectionActiveProvider(
        programProjectionDeadline(
          view.setup.accessExpiresAt,
          view.review?.accessExpiresAt,
        ),
      ),
    );
    if (!active) {
      _editing = null;
      _editingSetup = null;
      _membershipSetup = null;
      _membership = null;
      _membershipGroups = {};
      _membershipEpoch++;
      return expired;
    }
    if (_editing != null && !identical(view.setup, _editingSetup)) {
      // A rebuilt account, authority or source read cannot keep a private
      // draft from the previous projection lifetime.
      _editing = null;
      _editingSetup = null;
    }
    if (_membershipSetup != null && !identical(view.setup, _membershipSetup)) {
      _membershipSetup = null;
      _membership = null;
      _membershipGroups = {};
      _membershipEpoch++;
    }
    if (_membershipSetup case final setup?) {
      final membershipActive = ref.watch(
        programProjectionActiveProvider(
          programProjectionDeadline(
            setup.accessExpiresAt,
            _membership?.accessExpiresAt,
          ),
        ),
      );
      if (!membershipActive) return expired;
      final membership = _membership;
      final tooMany =
          _membershipGroups.length > HostProgramLodgingMembershipBody.maxGroups;
      final saveFailed = _savingMembership ? error : null;
      return (
        title: l10n.hostProgramLodgingMembershipTitle,
        close: () => close(_closeMembership),
        body: HostProgramLodgingMembershipBody(
          catalog: setup.catalog!,
          membership: membership,
          selectedGroups: _membershipGroups,
          loading: view.busy && !_savingMembership,
          error: _savingMembership ? null : error,
          onChooseGuest: (id) => _action(() => _chooseMembershipGuest(id)),
          onGroupsChanged: (ids) => setState(() => _membershipGroups = ids),
        ),
        dock: membership == null
            ? null
            : CatchDock(
                header: tooMany || saveFailed != null
                    ? CatchNotice.inline(
                        tone: tooMany
                            ? CatchNoticeTone.warning
                            : CatchNoticeTone.danger,
                        body: tooMany
                            ? l10n.hostProgramLodgingMembershipTooMany
                            : saveFailed!,
                      )
                    : null,
                primary: CatchDockAction(
                  key: const ValueKey<String>(
                    'host-programme-lodging-member-save',
                  ),
                  label: l10n.hostProgramLodgingMembershipSave,
                  loading: view.busy && _savingMembership,
                  onPressed: tooMany ? null : () => _action(_saveMembership),
                ),
              ),
      );
    }
    if (_editing case final editing?) {
      return _planner(
        HostProgramLodgingSetupScreen(
          key: ObjectKey(editing),
          onClose: () => close(() {
            setState(() => _editing = null);
            _controller.refresh();
          }),
          initial: editing,
          resolveDates: (arrival, departure) => _controller.resolveDates(
            editing.catalog.timezone,
            arrival,
            departure,
          ),
          onSave: (draft, adoptions) async {
            await _controller.saveDraft(draft, adoptions: adoptions);
            if (mounted) setState(() => _editing = null);
          },
        ),
      );
    }
    final review = view.review;
    if (review == null) {
      void open(Future<void> Function() page, {required bool membership}) {
        if (view.busy) return;
        setState(() => _openingMembership = membership);
        _action(page);
      }

      return _planner(
        CatchPageBody.sections([
          header,
          CatchEmptyState(
            icon: CatchIcons.hotel,
            title: l10n.hostProgramLodgingNone,
            message: l10n.hostProgramLodgingSetupMissing,
            actions: [
              if (error != null && !_openingMembership)
                CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
              CatchButton(
                key: const ValueKey<String>(
                  'host-programme-lodging-start-setup',
                ),
                label: l10n.hostProgramLodgingSetup,
                status: view.busy && !_openingMembership
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: () => open(_openSetup, membership: false),
              ),
            ],
          ),
          CatchSection(
            children: [
              if (error != null && _openingMembership)
                CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
              CatchLinkRow(
                key: const ValueKey<String>(
                  'host-programme-lodging-start-membership',
                ),
                title: l10n.hostProgramLodgingMembershipTitle,
                busy: view.busy && _openingMembership,
                onTap: () => open(_openMembership, membership: true),
              ),
            ],
          ),
        ]),
      );
    }
    return _planner(
      HostProgramLodgingBody(
        state: view,
        review: review,
        onBack: _back,
        onPreview: _destinations,
        onMove: _move,
        onDecide: (action, {hotelId}) =>
            _action(() => _controller.decide(action, hotelId: hotelId)),
        onMembership: () => _action(_openMembership),
        onEditSetup: () => _action(_openSetup),
        onRegenerate: () => _action(_controller.regenerate),
        onRefresh: _refresh,
      ),
    );
  }
}
