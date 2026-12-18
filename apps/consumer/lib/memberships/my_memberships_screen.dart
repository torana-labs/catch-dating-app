import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/memberships/host_membership_section.dart';
import 'package:catch_consumer_app/memberships/my_memberships_controller.dart';
import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_consumer_app/memberships/my_memberships_view_model.dart';
import 'package:catch_dating_app/pages/memberships/host_membership_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Consumer "My memberships": every paid membership, its savings and the
/// self-serve pause, resume and cancel actions.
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
          builder: (context, uid) => uid == null
              ? CatchPageBody.screen(
                  variant: CatchPageBodyVariant.fixed,
                  children: [
                    CatchEmptyState(
                      icon: CatchIcons.locked,
                      title: l10n.membershipsSignInTitle,
                      message: l10n.membershipsSignInBody,
                    ),
                  ],
                )
              : MyMembershipsBody(uid: uid),
        ),
      ),
    );
  }
}

class MyMembershipsBody extends ConsumerWidget {
  const MyMembershipsBody({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = myMembershipsViewModelProvider(uid);
    final change = ref.watch(MyMembershipsController.changeMutation);
    final inFlight = ref.watch(myMembershipsControllerProvider);
    return CatchAsyncBoundary<MyMembershipsState>(
      value: ref.watch(provider),
      errorContext: AppErrorContext.payments,
      onRetry: () => ref.invalidate(provider),
      builder: (context, state) => MyMembershipsList(
        state: state,
        now: DateTime.now(),
        pendingChange: change.isPending ? inFlight : null,
        error: change.hasError
            ? CatchLocalizedErrorBanner.mutation(
                mutation: change,
                context: AppErrorContext.payments,
              )
            : null,
        onAction: (membership, action) async {
          if (!await _confirm(context, membership, action)) return;
          if (!context.mounted) return;
          await MyMembershipsController.changeMutation.run(
            ref,
            (tx) => tx
                .get(myMembershipsControllerProvider.notifier)
                .change(membershipId: membership.id, action: action),
          );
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
        copy: catchDialogCopy(l10n),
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
    required this.state,
    required this.now,
    required this.onAction,
    this.pendingChange,
    this.error,
  });

  final MyMembershipsState state;
  final DateTime now;
  final void Function(HostMembership membership, HostMembershipAction action)
  onAction;

  /// The change on its way: its button spins and every other waits.
  final MembershipChange? pendingChange;
  final Widget? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.isEmpty) {
      return CatchPageBody.screen(
        variant: CatchPageBodyVariant.fixed,
        children: [
          CatchEmptyState(
            icon: CatchIcons.membership,
            title: l10n.membershipsEmptyTitle,
            message: l10n.membershipsEmptyBody,
          ),
        ],
      );
    }
    return CatchPageBody.screen(
      variant: CatchPageBodyVariant.fixed,
      children: [
        ?error,
        CatchSurface(
          key: const ValueKey('host-membership-total-saved'),
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText(
                l10n.membershipsTotalSavedTitle,
                variant: CatchTextVariant.labelKicker,
              ),
              CatchText(
                hostMembershipPrice(state.totalSavedInPaise),
                variant: CatchTextVariant.displaySm,
                numeric: true,
              ),
              CatchText(
                l10n.membershipsTotalSavedBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ),
        for (final row in state.rows)
          HostMembershipSection(
            row: row,
            now: now,
            pendingAction: pendingChange?.membershipId == row.membership.id
                ? pendingChange?.action
                : null,
            enabled: pendingChange == null,
            onAction: (action) => onAction(row.membership, action),
          ),
      ],
    );
  }
}
