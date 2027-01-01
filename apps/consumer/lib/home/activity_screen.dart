import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/home/activity_controller.dart';
import 'package:catch_consumer_app/home/notification_route_util.dart';
import 'package:catch_consumer_app/home/notifications_list_state.dart';
import 'package:catch_consumer_app/home/notifications_list_view_model.dart';
import 'package:catch_consumer_app/home/safety_appeal_controller.dart';
import 'package:catch_consumer_app/home/widgets/activity_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_safety/data/safety_notice_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  /// The notification whose page did not open, until another is pressed.
  String? _failedId;

  @override
  Widget build(BuildContext context) {
    final uidAsync = ref.watch(uidProvider);
    final uid = catchAsyncStateFromAsyncValue(uidAsync).value;
    final notificationsAsync = uid == null
        ? null
        : ref.watch(watchActivityNotificationsProvider(uid));
    // Safety notices are a quiet extra: while they load or fail to load,
    // Activity shows without them.
    final notices = uid == null
        ? const <SafetyNotice>[]
        : catchAsyncStateFromAsyncValue(
                ref.watch(watchSafetyNoticesProvider(uid)),
              ).value ??
              const <SafetyNotice>[];
    final markAllReadMutation = ref.watch(
      ActivityController.markAllReadMutation,
    );
    final state = buildNotificationsListState(
      l10n: context.l10n,
      uid: uidAsync,
      notifications: notificationsAsync,
      now: DateTime.now(),
      markAllReadPending: markAllReadMutation.isPending,
    );

    final markAllRead = state.showMarkAllReadAction
        ? CatchTopBarAction(
            label: context
                .l10n
                .dashboardNotificationsListStateVisiblecopyMarkAllRead,
            onPressed: () => unawaited(
              _markAllRead(
                uid: state.uid!,
                notifications: state.unreadNotifications,
              ),
            ),
          )
        : null;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('activity-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.dashboardActivityScreenTitleActivity,
          back: const CatchTopBarBack(),
          action: markAllRead,
        ),
        body: CatchAsyncBoundary<String?>(
          value: uidAsync,
          errorContext: AppErrorContext.auth,
          onRetry: () => ref.invalidate(uidProvider),
          loadingBuilder: (_) => const ActivityScreenSkeleton(),
          errorBuilder: (context, error, _, onRetry) => ActivityScreenBody(
            state: NotificationsAccessError(error: error),
            onRetry: onRetry,
            onOpen: _openNotification,
          ),
          builder: (context, uid) {
            if (uid == null) {
              return ActivitySignedOutEmptyState(
                onSignIn: () => context.go(
                  signInLocation(from: Routes.notificationsScreen.path),
                ),
              );
            }
            return CatchAsyncBoundary<List<ActivityNotification>>(
              value:
                  notificationsAsync ??
                  const AsyncLoading<List<ActivityNotification>>(),
              loadingBuilder: (_) => const ActivityScreenSkeleton(),
              onRetry: () =>
                  ref.invalidate(watchActivityNotificationsProvider(uid)),
              errorBuilder: (context, error, _, onBoundaryRetry) =>
                  ActivityScreenBody(
                    state: NotificationsActivityError(uid: uid, error: error),
                    onRetry: onBoundaryRetry,
                    onOpen: _openNotification,
                  ),
              builder: (context, _) => ActivityScreenBody(
                state: state,
                notices: notices,
                error: failedMutationError(markAllReadMutation),
                failedId: _failedId,
                onAppeal: (notice) => unawaited(_appeal(notice)),
                onRetry: state.uid == null
                    ? null
                    : () {
                        ref.invalidate(
                          watchActivityNotificationsProvider(state.uid!),
                        );
                      },
                onOpen: _openNotification,
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _markAllRead({
    required String uid,
    required List<ActivityNotification> notifications,
  }) async {
    final unread = notifications
        .where((notification) => notification.isUnread)
        .toList(growable: false);
    if (unread.isEmpty) return;
    final markReadAction =
        context.l10n.dashboardActivityScreenVisiblecopyMarkNotificationsRead;
    final activityResource =
        context.l10n.dashboardActivityScreenVisiblecopyActivityScreen;
    // Read before the await: a failure that lands after the screen closed is
    // still logged.
    final logger = ref.read(errorLoggerProvider);
    try {
      await ActivityController.markAllReadMutation.run(
        ref,
        (tx) async => tx
            .get(activityControllerProvider.notifier)
            .markAllRead(notifications: unread, uid: uid),
      );
    } catch (error, stackTrace) {
      logger.logAppException(
        normalizeBackendError(
          error,
          stackTrace: stackTrace,
          context: BackendErrorContext(
            service: BackendService.local,
            action: markReadAction,
            resource: activityResource,
          ),
        ),
      );
    }
  }

  /// Asks why the decision is wrong and sends the appeal from the sheet,
  /// which closes once it is sent.
  Future<void> _appeal(SafetyNotice notice) async {
    final actionId = notice.actionId;
    if (actionId == null) return;
    final l10n = context.l10n;
    SafetyAppealController.appealMutation.reset(ref);
    var text = '';
    final sent = await showCatchBottomSheet<bool>(
      context: context,
      builder: (_) => Consumer(
        builder: (sheetContext, ref, _) {
          final appeal = ref.watch(SafetyAppealController.appealMutation);
          return StatefulBuilder(
            builder: (context, setSheetState) => CatchFormScope(
              limits: _appealLimits,
              child: CatchSheet.sections(
                [
                  CatchTextField.paragraph(
                    field: _AppealField.text,
                    label: l10n.dashboardActivityAppealField,
                    lines: 4,
                    value: text,
                    onChanged: (value) => setSheetState(() => text = value),
                  ),
                ],
                title: l10n.dashboardActivityAppealTitle,
                error: appeal.hasError
                    ? mutationErrorMessage(appeal, l10n: l10n)
                    : null,
                primary: CatchDockAction(
                  key: const ValueKey<String>('activity-appeal-send'),
                  label: l10n.dashboardActivityAppealSend,
                  loading: appeal.isPending,
                  onPressed: text.trim().isEmpty
                      ? null
                      : () => unawaited(
                          _sendAppeal(
                            sheetContext,
                            actionId: actionId,
                            text: text,
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (sent == true && mounted) {
      showCatchNotice(
        context,
        l10n.dashboardActivityAppealSent,
        tone: CatchNoticeTone.success,
      );
    }
  }

  /// Sends the appeal and closes the sheet. A decision already appealed or
  /// no longer in force cannot be appealed, so that refusal says so and
  /// closes the sheet too.
  Future<void> _sendAppeal(
    BuildContext sheetContext, {
    required String actionId,
    required String text,
  }) async {
    final l10n = context.l10n;
    try {
      await SafetyAppealController.appealMutation.run(
        ref,
        (tx) => tx
            .get(safetyAppealControllerProvider.notifier)
            .appeal(actionId: actionId, text: text),
      );
    } on Object catch (error) {
      if (!mounted) return;
      if (backendCallableErrorIdentity(error)?.code == 'failed-precondition') {
        showCatchNotice(
          context,
          l10n.dashboardActivityAppealClosed,
          tone: CatchNoticeTone.warning,
        );
        if (sheetContext.mounted) Navigator.of(sheetContext).pop(false);
      }
      // Any other failure stands in the sheet, over its button.
      return;
    }
    if (sheetContext.mounted) Navigator.of(sheetContext).pop(true);
  }

  Future<void> _openNotification(NotificationRowDisplay row) async {
    final route = row.route;
    if (route == null) return;
    setState(() => _failedId = null);
    final opened = await openNotificationRoute(context, route);
    if (mounted && !opened) setState(() => _failedId = row.id);
  }
}

class ActivityScreenSkeleton extends StatelessWidget {
  const ActivityScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const CatchPageBody.sections([ActivitySectionSkeleton()]);
  }
}

/// Activity's rows: the safety notices from the team first, when there are
/// any, then the guest's activity by day.
class ActivityScreenBody extends StatelessWidget {
  const ActivityScreenBody({
    super.key,
    required this.state,
    this.onRetry,
    required this.onOpen,
    this.failedId,
    this.notices = const <SafetyNotice>[],
    this.onAppeal,
    this.error,
  });

  final NotificationsListState state;

  /// Why Mark all read did not go through; it stands under the bar its button
  /// is in.
  final Object? error;
  final VoidCallback? onRetry;
  final ValueChanged<NotificationRowDisplay> onOpen;

  /// The notification whose page did not open.
  final String? failedId;

  /// Safety notices from the team, newest first; none hides the section.
  final List<SafetyNotice> notices;

  /// Appeals the decision a notice is about; null hides Appeal.
  final ValueChanged<SafetyNotice>? onAppeal;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appeal = onAppeal;
    final section = ActivitySection.fromState(
      state: state,
      onRetry: onRetry,
      onOpen: onOpen,
      failedId: failedId,
    );
    // A page with nothing but one message shows it in the middle.
    if (notices.isEmpty && state is! NotificationsContent) return section;
    return CatchPageBody.sections([
      if (error case final error?)
        CatchLocalizedErrorBanner(error, context: AppErrorContext.dashboard),
      if (notices.isNotEmpty)
        CatchSection(
          key: const ValueKey<String>('activity-safety-notices'),
          title: l10n.dashboardActivityFromCatch,
          children: [
            for (final notice in notices)
              CatchIndexRow(
                key: ValueKey<String>('activity-safety-notice-${notice.id}'),
                icon: CatchIcons.info,
                iconTone: CatchIndexRowTone.warning,
                title: notice.title,
                titleMaxLines: 2,
                body: notice.body,
                meta: switch (notice.createdAt) {
                  final createdAt? => AppTimeFormatters.monthDayYear(createdAt),
                  null => null,
                },
                onTap: null,
                end: notice.canAppeal && appeal != null
                    ? CatchRowEnd.action(
                        label: l10n.dashboardActivityAppeal,
                        onPressed: () => appeal(notice),
                      )
                    : const CatchRowEnd.none(),
              ),
          ],
        ),
      section,
    ]);
  }
}

enum _AppealField { text }

final _appealLimits = <_AppealField, CatchFieldLimits>{
  _AppealField.text:
      CatchContractConstraints.submitSafetyAppealCallablePayloadText.limits,
};
