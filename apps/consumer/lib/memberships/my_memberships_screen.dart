import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/memberships/host_membership_section.dart';
import 'package:catch_consumer_app/memberships/my_memberships_controller.dart';
import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_consumer_app/memberships/my_memberships_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_pages/memberships/host_membership_join_controller.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Consumer "My memberships": every paid membership, its savings, the
/// self-serve pause, resume and cancel actions, and paying a prepaid
/// membership's next period.
class MyMembershipsScreen extends ConsumerWidget {
  const MyMembershipsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('my-memberships-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.membershipsScreenTitle,
          back: CatchTopBarBack(label: l10n.membershipsBack),
        ),
        body: CatchAsyncBoundary<String?>(
          value: ref.watch(uidProvider),
          errorContext: AppErrorContext.auth,
          onRetry: () => ref.invalidate(uidProvider),
          loadingBuilder: (_) => MyMembershipsList.idle(),
          builder: (context, uid) => uid == null
              ? MyMembershipsList.idle(
                  data: CatchData.empty(
                    CatchEmptyState(
                      icon: CatchIcons.locked,
                      title: l10n.membershipsSignInTitle,
                      message: l10n.membershipsSignInBody,
                      actions: [
                        CatchButton(
                          label: l10n.sharedActionSignIn,
                          onPressed: () => context.go(
                            signInLocation(
                              from: Routes.myMembershipsScreen.path,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : MyMembershipsBody(uid: uid),
        ),
      ),
    );
  }
}

class MyMembershipsBody extends ConsumerStatefulWidget {
  const MyMembershipsBody({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<MyMembershipsBody> createState() => _MyMembershipsBodyState();
}

class _MyMembershipsBodyState extends ConsumerState<MyMembershipsBody>
    with WidgetsBindingObserver {
  /// The prepaid renewal started here, kept until it is paid.
  ({String membershipId, HostMembershipCheckout? checkout})? _renewal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the provider's page: ask whether the period was paid.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final checkout = _renewal?.checkout;
    if (state == AppLifecycleState.resumed &&
        checkout?.state == HostMembershipCheckoutState.open &&
        !ref.read(HostMembershipJoinController.refreshMutation).isPending) {
      unawaited(_check(checkout!));
    }
  }

  /// A renewal pays the membership's own plan and interval through the join
  /// flow, which opens the provider's page.
  Future<void> _renew(HostMembership membership) async {
    _forgetFailures(membership.id);
    setState(() => _renewal = (membershipId: membership.id, checkout: null));
    try {
      final checkout = await HostMembershipJoinController.startMutation.run(
        ref,
        (tx) => tx
            .get(hostMembershipJoinControllerProvider.notifier)
            .start(
              organizerId: membership.organizerId,
              planId: membership.planId,
              interval: membership.interval,
            ),
      );
      if (mounted) {
        setState(
          () => _renewal = (membershipId: membership.id, checkout: checkout),
        );
      }
    } catch (_) {
      // The mutation holds the refusal; the list shows it.
      return;
    }
  }

  Future<void> _reopen(String membershipId, Uri url) async {
    _forgetFailures(membershipId);
    try {
      await HostMembershipJoinController.reopenMutation.run(
        ref,
        (tx) =>
            tx.get(hostMembershipJoinControllerProvider.notifier).reopen(url),
      );
    } on Object {
      // The list says it at the membership.
      return;
    }
  }

  /// The next thing tried at a membership takes down what failed there before.
  void _forgetFailures(String membershipId) {
    for (final action in [
      MyMembershipsController.changeMutation(membershipId),
      if (_renewal?.membershipId == membershipId) ...[
        HostMembershipJoinController.startMutation,
        HostMembershipJoinController.refreshMutation,
        HostMembershipJoinController.reopenMutation,
      ],
    ]) {
      if (ref.read(action).hasError) action.reset(ref);
    }
  }

  Future<void> _check(HostMembershipCheckout checkout) async {
    final membershipId = _renewal?.membershipId;
    if (membershipId == null) return;
    _forgetFailures(membershipId);
    try {
      final next = await HostMembershipJoinController.refreshMutation.run(
        ref,
        (tx) => tx
            .get(hostMembershipJoinControllerProvider.notifier)
            .refresh(checkout.checkoutId),
      );
      if (!mounted) return;
      // Paid: the membership itself now shows the new period.
      setState(
        () => _renewal = next.state == HostMembershipCheckoutState.authorized
            ? null
            : (membershipId: membershipId, checkout: next),
      );
    } catch (_) {
      return;
    }
  }

  void _onRenewal(HostMembership membership, MembershipRenewalStep step) {
    final checkout = _renewal?.membershipId == membership.id
        ? _renewal?.checkout
        : null;
    switch (step) {
      case MembershipRenewalStep.start:
        unawaited(_renew(membership));
      case MembershipRenewalStep.check:
        if (checkout != null) unawaited(_check(checkout));
      case MembershipRenewalStep.reopen:
        if (checkout?.authorizationUrl case final url?) {
          unawaited(_reopen(membership.id, url));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    keepNewestMutationFailure(ref, [
      HostMembershipJoinController.startMutation,
      HostMembershipJoinController.refreshMutation,
    ]);
    final provider = myMembershipsViewModelProvider(widget.uid);
    final changes = ref.watch(myMembershipsControllerProvider);
    final start = ref.watch(HostMembershipJoinController.startMutation);
    final refresh = ref.watch(HostMembershipJoinController.refreshMutation);
    final reopen = ref.watch(HostMembershipJoinController.reopenMutation);
    final renewal = _renewal;
    final renewalFailed = renewal == null
        ? null
        : start.hasError
        ? start
        : refresh.hasError
        ? refresh
        : null;
    return CatchAsyncBoundary<MyMembershipsState>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      loadingBuilder: (_) => MyMembershipsList.idle(),
      errorBuilder: (context, error, _, onRetry) => MyMembershipsList(
        data: catchDataFailed(
          context,
          error,
          failed: context.l10n.membershipsFailed,
          errorContext: AppErrorContext.payments,
          onRetry: onRetry,
        ),
        now: DateTime.now(),
        onAction: (_, _) {},
      ),
      builder: (context, state) => MyMembershipsList(
        data: CatchData.ready(state),
        now: DateTime.now(),
        pendingChanges: changes,
        failures: {
          if (renewalFailed != null)
            renewal!.membershipId: ?failedMutationError(renewalFailed),
          for (final row in state.rows)
            row.membership.id: ?failedMutationError(
              ref.watch(
                MyMembershipsController.changeMutation(row.membership.id),
              ),
            ),
        },
        renewal: renewal == null
            ? null
            : (
                membershipId: renewal.membershipId,
                checkout: renewal.checkout,
                pending: start.isPending
                    ? MembershipRenewalStep.start
                    : refresh.isPending
                    ? MembershipRenewalStep.check
                    : null,
              ),
        reopenFailed: reopen.hasError,
        onRenewal: _onRenewal,
        onFindEvents: () => context.go(Routes.exploreScreen.path),
        onAction: (membership, action) async {
          if (!await _confirm(context, membership, action)) return;
          if (!mounted) return;
          _forgetFailures(membership.id);
          MyMembershipsController.changeMutation(membership.id)
              .run(
                ref,
                (tx) => tx
                    .get(myMembershipsControllerProvider.notifier)
                    .change(membershipId: membership.id, action: action),
              )
              .ignore();
        },
      ),
    );
  }

  /// Pause and cancel ask first; resume runs straight away.
  Future<bool> _confirm(
    BuildContext context,
    HostMembership membership,
    HostMembershipAction action,
  ) async {
    final l10n = context.l10n;
    if (action != HostMembershipAction.resume) {
      final confirmed = await showCatchConfirmDialog(
        context: context,
        title: action == HostMembershipAction.pause
            ? l10n.membershipsConfirmPauseTitle
            : l10n.membershipsConfirmCancelTitle,
        message: action == HostMembershipAction.pause
            ? l10n.membershipsConfirmPauseBody(planName: membership.planName)
            : l10n.membershipsConfirmCancelBody(planName: membership.planName),
        confirmLabel: action == HostMembershipAction.pause
            ? l10n.membershipsActionPause
            : l10n.membershipsActionCancel,
        danger: action == HostMembershipAction.cancelAtPeriodEnd,
      );
      return confirmed == true;
    }
    return true;
  }
}

/// Provider-free list for previews and tests.
class MyMembershipsList extends StatelessWidget {
  const MyMembershipsList({
    super.key,
    required this.data,
    required this.now,
    required this.onAction,
    this.pendingChanges = const [],
    this.failures = const {},
    this.renewal,
    this.reopenFailed = false,
    this.onRenewal,
    this.onFindEvents,
  });

  /// While there is nothing to act on: still loading, or signed out.
  MyMembershipsList.idle({super.key, this.data = const CatchData.loading()})
    : now = DateTime.now(),
      onAction = ((_, _) {}),
      pendingChanges = const [],
      failures = const {},
      renewal = null,
      reopenFailed = false,
      onRenewal = null,
      onFindEvents = null;

  final CatchData<MyMembershipsState> data;
  final DateTime now;
  final void Function(HostMembership membership, HostMembershipAction action)
  onAction;

  /// The changes asked for and not done yet: their buttons spin.
  final List<MembershipChange> pendingChanges;

  /// Why a change or a renewal did not go through, by its membership.
  final Map<String, Object> failures;

  /// The prepaid renewal the member started. One payment page at a time: while
  /// a step is on its way, no other membership can be renewed.
  final MembershipRenewal? renewal;

  /// The payment page of [renewal] did not open again.
  final bool reopenFailed;

  /// Starts, checks or reopens a prepaid renewal; null offers none.
  final void Function(HostMembership membership, MembershipRenewalStep step)?
  onRenewal;

  /// Where a member without memberships goes next.
  final VoidCallback? onFindEvents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<MyMembershipsState>(
      data: switch (data) {
        CatchDataReady(:final value) when value.isEmpty => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.membership,
            title: l10n.membershipsEmptyTitle,
            message: l10n.membershipsEmptyBody,
            actions: [
              if (onFindEvents case final onFindEvents?)
                CatchButton(
                  label: l10n.sharedActionFindEvents,
                  onPressed: onFindEvents,
                ),
            ],
          ),
        ),
        final data => data,
      },
      sample: MyMembershipsState.sample,
      lane: CatchPageBodySize.reading,
      sectionsBuilder: (state) => [
        // The membership is gone since: it has no buttons to say this over.
        for (final MapEntry(:key, :value) in failures.entries)
          if (!state.rows.any((row) => row.membership.id == key))
            CatchLocalizedErrorBanner(
              value,
              title: l10n.membershipsUpdateFailed,
              context: AppErrorContext.payments,
            ),
        CatchMetricSection(
          key: const ValueKey('host-membership-total-saved'),
          children: [
            CatchMetricTile.stat(
              label: l10n.membershipsTotalSavedTitle,
              value: [
                for (final total in state.savedTotals)
                  hostMembershipPrice(
                    total.amountInPaise,
                    currency: total.currency,
                  ),
              ].join(' · '),
              note: l10n.membershipsTotalSavedBody,
            ),
          ],
        ),
        for (final row in state.rows)
          HostMembershipSection(
            row: row,
            now: now,
            pendingActions: {
              for (final change in pendingChanges)
                if (change.membershipId == row.membership.id) change.action,
            },
            onAction: (action) => onAction(row.membership, action),
            error: failures[row.membership.id],
            renewal: renewal?.membershipId == row.membership.id
                ? renewal
                : null,
            reopenFailed:
                reopenFailed && renewal?.membershipId == row.membership.id,
            onRenewal: switch (onRenewal) {
              final onRenewal?
                  when renewal?.pending == null ||
                      renewal?.membershipId == row.membership.id =>
                (step) => onRenewal(row.membership, step),
              _ => null,
            },
          ),
      ],
    );
  }
}
