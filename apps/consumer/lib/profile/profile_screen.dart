import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/your_plans_controller.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state_provider.dart';
import 'package:catch_consumer_app/profile/you_body.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The You tab: who the guest is and the places that are theirs, redrawn
/// from RbAppYou. Profile editing is pushed from its Edit link.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _hostAppFailed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = ref.watch(selfProfileScreenStateProvider);
    // The plan, saved, membership and payment lines are details on navigation
    // rows: each
    // stays hidden until its read answers, and the row still opens.
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    // The same plans that the row opens.
    final plans = uid == null
        ? null
        : ref.watch(
            yourPlansStateProvider(
              uid: uid,
              now: ref.watch(dashboardNowProvider),
            ),
          );
    final counts = plans?.status == YourPlansStatus.ready ? plans : null;
    final payments = uid == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchPaymentsForUserProvider(uid)),
          ).value;
    final memberships = uid == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchMyHostMembershipsProvider(uid)),
          ).value;
    final user = profile.user;
    final state = YouState(
      status: switch (profile.status) {
        SelfProfileRouteStatus.loading => YouStatus.loading,
        SelfProfileRouteStatus.error => YouStatus.error,
        SelfProfileRouteStatus.unavailable => YouStatus.unavailable,
        SelfProfileRouteStatus.ready => YouStatus.content,
      },
      user: user,
      age: user?.ageOn(DateTime.now()),
      error: profile.error,
      upcomingCount: counts?.bookedCount,
      savedCount: counts?.saved.length,
      activeMembershipCount: memberships
          ?.where((membership) => membership.isCurrent)
          .length,
      lastPayment: payments == null ? null : youLastPayment(payments),
      noPayments: payments != null && !payments.any(youPaid),
      quality: switch (profile.previewProfile) {
        final preview? => profileQualitySummary(preview),
        null => null,
      },
    );

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('you-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: l10n.youTitle,
          actions: [
            CatchIconAction.toolbar(
              key: const ValueKey<String>('you-settings'),
              icon: CatchIcons.settings,
              tooltip: l10n.userProfileProfileSliverHeaderTooltipSettings,
              onPressed: () => _open(YouDestination.settings),
            ),
          ],
        ),
        body: YouBody(
          state: state,
          onOpen: _open,
          hostAppFailed: _hostAppFailed,
          onRetry: () => ref.invalidate(watchUserProfileProvider),
        ),
      ),
    );
  }

  void _open(YouDestination destination) {
    if (destination == YouDestination.finish) {
      unawaited(
        context.push(
          profileCompletionLocation(from: Routes.profileScreen.path),
        ),
      );
      return;
    }
    final route = switch (destination) {
      YouDestination.plans => Routes.calendarScreen,
      YouDestination.forms => Routes.formProfilesScreen,
      YouDestination.memberships => Routes.myMembershipsScreen,
      YouDestination.reviews => Routes.reviewsHistoryScreen,
      YouDestination.payments => Routes.paymentHistoryScreen,
      YouDestination.settings => Routes.settingsScreen,
      YouDestination.edit => Routes.profileEditScreen,
      YouDestination.activity => Routes.youActivityScreen,
      YouDestination.finish || YouDestination.hostApp => null,
    };
    if (route != null) {
      unawaited(context.pushNamed(route.name));
      return;
    }
    unawaited(_openHostApp());
  }

  Future<void> _openHostApp() async {
    setState(() => _hostAppFailed = false);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_ProfileScreenState._openHostApp:await:liveBrandProvider.future watch CAT156 -- Reads the live address of the host app before the tap opens it; the widget holds only that the last try failed.
      final brand = await ref.read(liveBrandProvider.future);
      // provider-graph: ownership-widget-async:_ProfileScreenState._openHostApp:await:externalLinkControllerProvider.openHostApp watch CAT156 -- Opening the host app through the platform link controller; the widget holds only that the last try failed, to say so until the next one.
      opened = await ref
          .read(externalLinkControllerProvider)
          .openHostApp(brand: brand);
    } on Object {
      // The notice over the link says it.
      opened = false;
    }
    if (!opened && mounted) setState(() => _hostAppFailed = true);
  }
}
