import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/onboarding/host_start_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// "How will you host?" (`/host/start`), where Host sends an account that
/// runs nothing yet.
///
/// Program staff invites for this number come first; Join accepts one and
/// opens that program's work. "Start your own" opens organizer setup. "Join a team" shows the number to
/// give an organizer; the screen watches the account's organizers and duties
/// and moves on by itself as soon as one arrives. "Not now" leaves for
/// Today's empty state: this is a place to arrive, not a lock.
class HostStartScreen extends ConsumerStatefulWidget {
  const HostStartScreen({super.key});

  @override
  ConsumerState<HostStartScreen> createState() => _HostStartScreenState();
}

class _HostStartScreenState extends ConsumerState<HostStartScreen> {
  var _joinOpen = false;
  var _left = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    // Depending on the route rebuilds this screen when setup, pushed over
    // it, closes; it only moves on while it is the visible route.
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    if (uid != null && uid.isNotEmpty) {
      _markRouted(uid);
      if (visible) _leaveOnceSomethingArrives(uid);
    }
    final phoneNumber = ref.watch(hostSignedInPhoneProvider);
    final invites = catchAsyncStateFromAsyncValue(
      ref.watch(myProgramStaffInvitesProvider),
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-start-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: l10n.hostStartTitle,
          action: CatchTopBarAction(
            label: l10n.hostStartNotNow,
            onPressed: () => _leave(Routes.hostTodayScreen),
          ),
        ),
        body: HostStartBody(
          phoneNumber: phoneNumber,
          joinOpen: _joinOpen,
          invites: invites.value ?? const [],
          onJoinInvite: _joinProgram,
          onRetryInvites: invites.hasError && invites.value == null
              ? () => ref.invalidate(myProgramStaffInvitesProvider)
              : null,
          onStartOwn: () => unawaited(
            context.pushNamed<void>(Routes.hostCreateOrganizerScreen.name),
          ),
          onJoin: () => setState(() => _joinOpen = true),
          onShareNumber: () => _shareNumber(phoneNumber),
        ),
      ),
    );
  }

  /// Arriving here, by redirect or by link, counts as the session's landing.
  void _markRouted(String uid) {
    if (ref.read(hostLandingRoutedProvider(uid))) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(hostLandingRoutedProvider(uid).notifier).markRouted();
    });
  }

  /// An organizer that adds this number, one started in setup, or a duty
  /// granted to it ends the wait: Today for an organizer, the work list for
  /// duties.
  void _leaveOnceSomethingArrives(String uid) {
    final organizers = catchAsyncStateFromAsyncValue(
      ref.watch(hostOperableOrganizersProvider(uid)),
    ).value;
    final work = catchAsyncStateFromAsyncValue(
      ref.watch(hostWorkAssignmentsProvider),
    ).value;
    if (organizers == null || work == null) return;
    final landing = hostLandingFor(organizers: organizers, work: work);
    switch (landing) {
      case HostLanding.start:
        return;
      case HostLanding.today:
        _leaveAfterFrame(Routes.hostTodayScreen);
      case HostLanding.work:
        _leaveAfterFrame(Routes.hostWorkScreen);
    }
  }

  void _leaveAfterFrame(Routes route) {
    if (_left) return;
    _left = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      hostSwitchTo(context, route);
    });
  }

  /// The program's work page accepts the invite, then opens the job.
  void _joinProgram(ProgramStaffInvite invite) {
    if (_left) return;
    _left = true;
    context.pushReplacementNamed(
      Routes.hostWorkProgramScreen.name,
      pathParameters: {'programId': invite.programId},
      queryParameters: {'invite': invite.id},
    );
  }

  void _leave(Routes route) {
    if (_left) return;
    _left = true;
    hostSwitchTo(context, route);
  }

  Future<void> _shareNumber(String? phoneNumber) async {
    if (phoneNumber == null || phoneNumber.isEmpty) return;
    final l10n = context.l10n;
    await ref
        .read(externalShareControllerProvider)
        .shareText(
          text: l10n.hostStartJoinShareText(number: phoneNumber),
          subject: l10n.appTitleHost,
        );
  }
}
