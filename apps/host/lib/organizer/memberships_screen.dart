import 'dart:async';

import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/memberships/host_membership_plan_screen.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/organizer/memberships_body.dart';
import 'package:catch_host_app/organizer/memberships_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/data/host_membership_admin_repository.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Paid memberships for one organizer: the programme, payouts, the billing
/// pause and the plans, through the existing memberships controller. A plan
/// opens on its own screen; payouts open Getting paid.
class OrganizerMembershipsScreen extends ConsumerStatefulWidget {
  const OrganizerMembershipsScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<OrganizerMembershipsScreen> createState() =>
      _OrganizerMembershipsScreenState();
}

class _OrganizerMembershipsScreenState
    extends ConsumerState<OrganizerMembershipsScreen> {
  /// The command sent last from here, and for whom: the one that runs or that
  /// failed.
  ({String organizerId, OrganizerMembershipsAction action})? _sent;

  String get organizerId => widget.organizerId;

  @override
  Widget build(BuildContext context) {
    void act(
      BuildContext context,
      OrganizerMembershipsAction action,
      String currencyCode,
    ) {
      final provider = hostMembershipsControllerProvider(organizerId);
      final change = HostMembershipsController.programMutation(organizerId);
      void run(HostMembershipProgramCommand command) {
        if (ref.read(change).isPending) {
          return;
        }
        setState(() => _sent = (organizerId: organizerId, action: action));
        unawaited(
          change
              .run(ref, (tx) => tx.get(provider.notifier).runProgram(command))
              .catchError((Object _) {
                // The page says it above what failed.
              }),
        );
      }

      switch (action) {
        case OrganizerMembershipsAction.enable:
          run(HostMembershipProgramCommand.enable);
        case OrganizerMembershipsAction.pauseBilling:
          run(HostMembershipProgramCommand.pauseBilling);
        case OrganizerMembershipsAction.resumeBilling:
          run(HostMembershipProgramCommand.resumeBilling);
        case OrganizerMembershipsAction.newPlan:
          unawaited(
            openHostMembershipPlan(
              context,
              organizerId: organizerId,
              currencyCode: currencyCode,
            ),
          );
        case OrganizerMembershipsAction.setUpPayouts:
          context.pushNamed(
            Routes.hostOrganizerPaymentsScreen.name,
            queryParameters: {'organizerId': organizerId},
          );
        case OrganizerMembershipsAction.retry:
          ref.invalidate(provider);
      }
    }

    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final command = ref.watch(
      HostMembershipsController.programMutation(organizerId),
    );
    final sent = _sent?.organizerId == organizerId ? _sent?.action : null;
    final failed = failedMutationError(command);
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.money)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.money,
      );
    } else {
      final provider = hostMembershipsControllerProvider(organizer.id);
      final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
      final currencyCode = currencyCodeForCityName(organizer.location);
      body = OrganizerMembershipsBody(
        state: OrganizerMembershipsState(
          program: value.value?.program,
          plans: value.value?.plans ?? const <HostMembershipPlan>[],
          running: command.isPending ? sent : null,
          failure: sent == null || failed == null
              ? null
              : (action: sent, error: failed),
          error: value.error,
        ),
        currency: currencyCode,
        onAction: (action) => act(context, action, currencyCode),
        onOpenPlan: (plan) => unawaited(
          openHostMembershipPlan(
            context,
            organizerId: organizerId,
            currencyCode: currencyCode,
            plan: plan,
          ),
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-memberships-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostMembershipsScreenTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }
}
