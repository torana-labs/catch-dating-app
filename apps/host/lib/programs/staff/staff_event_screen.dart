import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/programs/staff/staff_groups_screen.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One event a staff member works at, from the staff work list: the door
/// for that event, limited to what their grant allows.
///
/// It reads [hostEventOperatorAccessProvider] (the event, the organizer
/// managers and the account own `eventStaffGrants` row). A manager gets the
/// whole door; event staff get check-in and claim review only as their
/// grant allows, and the door says who they are and when the grant ends. A
/// cancelled event shows that instead of its guests. It writes nothing
/// itself; the door commands do, and the server checks each again.
///
/// Someone who looks after a group gets [StaffGroupsScreen] instead, with a
/// way to the door ([door]) when their grant also opens it.
class StaffEventScreen extends ConsumerWidget {
  const StaffEventScreen({super.key, required this.eventId, this.door = false});

  final String eventId;

  /// Opens the door even for someone who has groups.
  final bool door;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = catchAsyncStateFromAsyncValue(
      ref.watch(hostEventOperatorAccessProvider(eventId)),
    );
    final cancelled = access.value?.eventStatus == 'cancelled';
    final manager = access.value?.actorRole == HostEventOperatorRole.manager;
    var checkingDuties = false;
    if (!door && !cancelled && !manager) {
      final account = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
      final uid = account.value;
      final own = uid == null
          ? null
          : catchAsyncStateFromAsyncValue(
              ref.watch(
                hostOwnEventStaffGrantProvider(eventId: eventId, uid: uid),
              ),
            );
      final grant = own?.value;
      // Group staff cannot read a private event, so its refusal can arrive
      // before their grant does; wait for the grant before showing it.
      checkingDuties =
          access.error != null && (own?.isLoading ?? account.isLoading);
      if (grant != null &&
          grant.hasGroupDutyAt(ref.watch(appClockProvider).now())) {
        return StaffGroupsScreen(
          organizerId: grant.organizerId,
          eventId: eventId,
          hasDoor: access.hasData,
        );
      }
    }
    if (access.value case final value? when value.eventStatus != 'cancelled') {
      return DoorScreen(eventId: eventId, access: doorAccessFor(value));
    }
    final l10n = context.l10n;
    void back() =>
        hostWorkspaceBack(context, fallback: Routes.hostWorkScreen.path);
    final Widget body = switch (access) {
      CatchAsyncState(hasData: true) => CatchEmptyState.because(
        CatchEmptyReason.gone(
          title: l10n.hostsEventOperatorCancelledTitle,
          message: l10n.hostsEventOperatorCancelledMessage,
          back: CatchEmptyAction(
            key: const ValueKey<String>('staff-event-back'),
            label: l10n.hostStaffBackToJobs,
            onPressed: back,
          ),
        ),
        icon: CatchIcons.eventUnavailable,
      ),
      CatchAsyncState(:final error?) when !checkingDuties =>
        CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedThisEvent,
          context: AppErrorContext.event,
          // Retry the listeners access is built from, not the composition.
          onRetry: () => ref
            ..invalidate(hostOperatorEventProvider(eventId))
            ..invalidate(hostOperatorOrganizerManagerIdsProvider)
            ..invalidate(hostOwnEventStaffGrantProvider),
        ),
      _ => const CatchSkeleton.page(CatchSkeletonBlock.rows),
    };
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen(
        key: const ValueKey<String>('staff-event-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: access.value?.title ?? l10n.doorTitle,
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: back,
          ),
        ),
        body: CatchPageBody.screen(child: body),
      ),
    );
  }
}

/// The door an operator access opens: check-in and claims from its
/// permissions, the guest list itself only for a manager.
DoorAccess doorAccessFor(HostEventOperatorAccess access) => DoorAccess(
  checkIn: access.has(HostEventOperatorPermission.setAttendance),
  reviewClaims: access.has(HostEventOperatorPermission.reviewRuntimeClaims),
  manage: access.actorRole == HostEventOperatorRole.manager,
  role: access.actorRole == HostEventOperatorRole.manager
      ? DoorRole.manager
      : DoorRole.staff,
  until: access.grantExpiresAt,
);
