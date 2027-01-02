import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_group_duty_board_section.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The event day for someone who looks after a group: only their own groups,
/// and only the records their duty allows. It shows no payments, no other
/// groups and no form answers, because the server never sends them.
class StaffGroupsScreen extends ConsumerWidget {
  const StaffGroupsScreen({
    super.key,
    required this.organizerId,
    required this.eventId,
    required this.hasDoor,
  });

  final String organizerId;
  final String eventId;

  /// Whether the same person can also open the event's door.
  final bool hasDoor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final account = catchAsyncStateFromAsyncValue(
      ref.watch(authenticatedSessionProvider),
    );
    final session = account.value;
    final board = session == null
        ? null
        : eventGroupDutyBoardProvider(
            EventGroupDutyRead(
              session: session,
              organizerId: organizerId,
              eventId: eventId,
            ),
          );
    final AsyncValue<CachedRead<EventGroupDuties>> duties = board != null
        ? ref.watch(board)
        : switch (account.error) {
            final error? => AsyncError(
              error,
              account.stackTrace ?? StackTrace.empty,
            ),
            null => const AsyncLoading(),
          };
    final shown = catchAsyncStateFromAsyncValue(duties).value;
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen(
        key: const ValueKey<String>('staff-groups-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: shown?.data.eventTitle ?? l10n.staffGroupsTitle,
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
        ),
        onRefresh: board == null ? null : () => ref.refresh(board.future),
        body: CatchPageBody.screen(
          child: CatchAsyncBoundary<CachedRead<EventGroupDuties>>(
            value: duties,
            errorContext: AppErrorContext.event,
            initialLoadTimeout: CachePolicies.liveOperations.firstLoad,
            onRetry: () =>
                ref.invalidate(board ?? authenticatedSessionProvider),
            builder: (context, read) => CatchStack(
              gap: CatchStackGap.section,
              children: [
                if (read.data.groups.any(
                  (group) => group.guests.any((guest) => guest.visit != null),
                ))
                  CatchText(
                    l10n.eventSuccessAccountabilitySubtitle,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                for (final group in read.data.groups)
                  EventGroupDutyBoardSection(
                    key: ValueKey(group.scope.groupId),
                    group: group,
                    eventEndsAt: read.data.eventEndsAt,
                  ),
                if (hasDoor)
                  CatchSection(
                    children: [
                      CatchIndexRow(
                        key: const ValueKey<String>('staff-groups-door'),
                        title: l10n.staffGroupsDoor,
                        subtitle: l10n.staffGroupsDoorBody,
                        end: const CatchRowEnd.opens(),
                        onTap: () => context.pushNamed(
                          Routes.hostWorkEventScreen.name,
                          pathParameters: {'eventId': eventId},
                          queryParameters: const {'view': 'door'},
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
