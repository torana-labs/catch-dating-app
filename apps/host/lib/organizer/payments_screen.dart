import 'dart:async';

import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_section.dart';
import 'package:catch_host_app/organizer/payments/host_onboarded_connection_controller.dart';
import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Getting paid, for whoever may change it. It reads the payment connection
/// of each provider the market offers and runs the connection commands
/// through one connect entry point keyed by provider (the OAuth flow stays as
/// it is, and a hosted-onboarding provider opens its onboarding link). What
/// the organizer pays the platform is its own screen.
class OrganizerPaymentsScreen extends ConsumerWidget {
  const OrganizerPaymentsScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The sign-in provider's commands, through its connection controller.
    Future<void> signIn(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsState state,
      HostPaymentConnectionAction action,
    ) async {
      final connection = hostFormPaymentControllerProvider(organizer.id);
      switch (action) {
        case HostPaymentConnectionAction.connect:
          await ref.read(connection.notifier).connect();
        case HostPaymentConnectionAction.reconnect:
          await ref.read(connection.notifier).reconnect();
        case HostPaymentConnectionAction.refresh:
          await ref.read(connection.notifier).refresh();
        case HostPaymentConnectionAction.retry:
          ref.invalidate(connection);
        case HostPaymentConnectionAction.disconnect:
          final live = state.liveConnection;
          if (live == null) return;
          final l10n = context.l10n;
          final members = live.chargedMemberCount;
          // True also ends the memberships; null keeps the account.
          final endMemberships = await showCatchAdaptiveDialog<bool?>(
            context: context,
            title: l10n.hostOrganizerPaymentAccountDisconnectTitle(
              providerLabel: signInPaymentProvider.label,
            ),
            message: l10n.hostOrganizerPaymentAccountDisconnectBody(
              count: members,
              providerLabel: signInPaymentProvider.label,
            ),
            actions: [
              CatchDialogAction(label: l10n.hostOrganizerCancel, value: null),
              if (members > 0)
                CatchDialogAction(
                  label: l10n.hostOrganizerPaymentAccountDisconnectEnd,
                  value: true,
                  isDestructive: true,
                ),
              CatchDialogAction(
                label: members > 0
                    ? l10n.hostOrganizerPaymentAccountDisconnectOnly
                    : l10n.hostOrganizerPaymentAccountDisconnect,
                value: false,
                isDestructive: true,
              ),
            ],
          );
          if (endMemberships == null) return;
          await ref
              .read(connection.notifier)
              .disconnect(live.connectionId, endMemberships: endMemberships);
          if (!context.mounted) return;
          final left = ref
              .read(connection)
              .asData
              ?.value
              .setup
              .membershipsNotEnded;
          if (left != null && left > 0) {
            showCatchNotice(
              context,
              l10n.hostOrganizerPaymentAccountMembersLeft(
                count: left,
                providerLabel: signInPaymentProvider.label,
              ),
              tone: CatchNoticeTone.danger,
            );
          }
      }
    }

    // The hosted-onboarding provider's commands, through its connection
    // controller: Connect and Reconnect open or resume onboarding.
    Future<void> onboard(
      Organizer organizer,
      CatalogPaymentProvider provider,
      HostPaymentConnectionAction action,
    ) async {
      final account = hostOnboardedPaymentProvider(provider);
      if (account == null) return;
      final connection = hostOnboardedConnectionControllerProvider(
        organizer.id,
        account,
      );
      switch (action) {
        case HostPaymentConnectionAction.connect ||
            HostPaymentConnectionAction.reconnect:
          await ref
              .read(connection.notifier)
              .connect(
                country: countryIsoCodeForCityName(organizer.location),
                currency: currencyCodeForCityName(organizer.location),
              );
        case HostPaymentConnectionAction.refresh:
          await ref.read(connection.notifier).refresh();
        case HostPaymentConnectionAction.retry:
          ref.invalidate(connection);
        case HostPaymentConnectionAction.disconnect:
          return;
      }
    }

    // The connect entry point (#2955): every card's command arrives here
    // with its provider and goes to that provider's own flow. A key-based
    // provider's card runs its own commands, and a provider the app cannot
    // connect yet sends none.
    Future<void> connectAccount(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsState state,
      CatalogPaymentProvider provider,
      HostPaymentConnectionAction action,
    ) async {
      switch (hostPaymentConnectPath(provider)) {
        case HostPaymentConnectPath.signIn:
          await signIn(context, organizer, state, action);
        case HostPaymentConnectPath.onboarding:
          await onboard(organizer, provider, action);
        case HostPaymentConnectPath.secretKey || HostPaymentConnectPath.none:
          return;
      }
    }

    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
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
      final currencyCode = currencyCodeForCityName(organizer.location);
      // Only a market with a sign-in provider reads the sign-in connection.
      final signsIn = hostConnectableProviders(currencyCode).any(
        (provider) =>
            hostPaymentConnectPath(provider) == HostPaymentConnectPath.signIn,
      );
      final connection = signsIn
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostFormPaymentControllerProvider(organizer.id)),
            )
          : null;
      // Only a market with a hosted-onboarding provider reads that account.
      final onboardedProvider = hostConnectableProviders(
        currencyCode,
      ).map(hostOnboardedPaymentProvider).nonNulls.firstOrNull;
      final onboarded = onboardedProvider != null
          ? catchAsyncStateFromAsyncValue(
              ref.watch(
                hostOnboardedConnectionControllerProvider(
                  organizer.id,
                  onboardedProvider,
                ),
              ),
            )
          : null;
      final onboardedState = onboarded?.value;
      final setupState = connection?.value;
      final state = OrganizerPaymentsState(
        canDisconnect: member.isOwner,
        ownerName: member.ownerName,
        currencyCode: currencyCode,
        organizerType: organizer.organizerType,
        setup: setupState?.setup,
        connectionPending: setupState?.pending ?? false,
        connectionError: setupState?.error ?? connection?.error,
        onboarded: onboardedState?.connectionState,
        onboardedPending: onboardedState?.pending ?? false,
        onboardedError: onboardedState?.error ?? onboarded?.error,
      );
      // Route's Catch-collected payout (KYC) card stays hidden: its
      // organizerHostClaims precondition fails for new hosts, and the payout
      // flow it serves is not pursued (#1125). The backend is kept.
      body = OrganizerPaymentsBody(
        state: state,
        details: OrganizerPaymentDetailsSection(
          key: ValueKey<String>(organizer.id),
          organizerId: organizer.id,
          marketCurrency: currencyCode,
        ),
        onConnection: (provider, action) => unawaited(
          connectAccount(context, organizer, state, provider, action),
        ),
        keyConnection: (provider) => HostKeyConnectionCard(
          organizerId: organizer.id,
          provider: provider,
          canDisconnect: member.isOwner,
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-payments-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerTabPaidTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }
}
