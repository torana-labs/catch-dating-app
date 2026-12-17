import 'dart:async';

import 'package:catch_consumer_app/profile/activity/you_activity_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state_provider.dart';
import 'package:catch_consumer_app/profile/you_body.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_participation_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/saved_event_repository.dart';
import 'package:catch_dating_app/contexts/payments/data/payment_history_repository.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/profile_insights.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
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
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = ref.watch(selfProfileScreenStateProvider);
    final uid = ref.watch(uidProvider).value;
    final upcoming = uid == null
        ? null
        : ref.watch(watchEventParticipationsForUserProvider(uid)).value;
    final saved = uid == null
        ? null
        : ref.watch(watchSavedEventsForUserProvider(uid)).value;
    final payments = uid == null
        ? null
        : ref.watch(watchPaymentsForUserProvider(uid)).value;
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
      upcomingCount: upcoming?.length,
      savedCount: saved?.length,
      lastPayment: payments == null ? null : youLastPayment(payments),
      paymentsLoaded: payments != null,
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
          onRetry: () => ref.invalidate(watchUserProfileProvider),
        ),
      ),
    );
  }

  void _open(YouDestination destination) {
    final route = switch (destination) {
      YouDestination.plans => Routes.calendarScreen,
      YouDestination.saved => Routes.savedEventsScreen,
      YouDestination.forms => Routes.formProfilesScreen,
      YouDestination.memberships => Routes.myMembershipsScreen,
      YouDestination.reviews => Routes.reviewsHistoryScreen,
      YouDestination.payments => Routes.paymentHistoryScreen,
      YouDestination.settings => Routes.settingsScreen,
      YouDestination.edit ||
      YouDestination.activity ||
      YouDestination.hostApp => null,
    };
    if (route != null) {
      unawaited(context.pushNamed(route.name));
      return;
    }
    if (destination == YouDestination.edit) {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ProfileEditScreen()),
        ),
      );
      return;
    }
    if (destination == YouDestination.activity) {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const YouActivityScreen()),
        ),
      );
      return;
    }
    unawaited(_openHostApp());
  }

  Future<void> _openHostApp() async {
    final failed = context.l10n.youHostOpenFailed;
    var opened = false;
    try {
      opened = await ref
          .read(externalLinkControllerProvider)
          .openHostApp(brand: await ref.read(liveBrandProvider.future));
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) showCatchNotice(context, failed);
  }
}
