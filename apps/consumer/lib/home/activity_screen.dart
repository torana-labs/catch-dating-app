import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/home/activity_controller.dart';
import 'package:catch_consumer_app/home/notification_route_util.dart';
import 'package:catch_consumer_app/home/notifications_list_state.dart';
import 'package:catch_consumer_app/home/safety_appeal_controller.dart';
import 'package:catch_consumer_app/home/widgets/notification_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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
    final state = NotificationsListState(
      notificationsAsync == null
          ? const []
          : catchAsyncStateFromAsyncValue(notificationsAsync).value ?? const [],
      now: DateTime.now(),
      l10n: context.l10n,
      markingAllRead: markAllReadMutation.isPending,
    );
    final l10n = context.l10n;
    // The page in any of its states, whichever of the two reads says it.
    ActivityScreenBody page(CatchData<NotificationsListState> data) =>
        ActivityScreenBody(
          data: data,
          notices: notices,
          error: failedMutationError(markAllReadMutation),
          failedId: _failedId,
          onAppeal: (notice) => unawaited(_appeal(notice)),
          onOpen: _openNotification,
        );

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('activity-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.dashboardActivityScreenTitleActivity,
          back: const CatchTopBarBack(),
          action: uid == null || state.unread.isEmpty
              ? null
              : CatchTopBarAction(
                  label: context
                      .l10n
                      .dashboardNotificationsListStateVisiblecopyMarkAllRead,
                  onPressed: () =>
                      unawaited(_markAllRead(uid: uid, unread: state.unread)),
                ),
        ),
        body: CatchAsyncBoundary<String?>(
          value: uidAsync,
          onRetry: () => ref.invalidate(uidProvider),
          loadingBuilder: (_) => page(const CatchData.loading()),
          errorBuilder: (context, error, _, onRetry) => page(
            catchDataFailed(
              context,
              error,
              failed: l10n.dashboardActivitySectionTitleActivityUnavailable,
              errorContext: AppErrorContext.auth,
              onRetry: onRetry,
            ),
          ),
          builder: (context, uid) => uid == null
              ? page(
                  CatchData.empty(
                    CatchEmptyState(
                      icon: CatchIcons.notifications,
                      title: l10n.dashboardActivitySectionTitleNoActivityYet,
                      message:
                          l10n.dashboardActivitySectionMessageSignInAndBook,
                      actions: [
                        CatchButton(
                          label: l10n.sharedActionSignIn,
                          onPressed: () => context.go(
                            signInLocation(
                              from: Routes.notificationsScreen.path,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : CatchAsyncBoundary<List<ActivityNotification>>(
                  value:
                      notificationsAsync ??
                      const AsyncLoading<List<ActivityNotification>>(),
                  onRetry: () =>
                      ref.invalidate(watchActivityNotificationsProvider(uid)),
                  loadingBuilder: (_) => page(const CatchData.loading()),
                  errorBuilder: (context, error, _, onRetry) => page(
                    catchDataFailed(
                      context,
                      error,
                      failed:
                          l10n.dashboardActivitySectionTitleActivityUnavailable,
                      errorContext: AppErrorContext.dashboard,
                      onRetry: onRetry,
                    ),
                  ),
                  builder: (context, _) => page(CatchData.ready(state)),
                ),
        ),
      ),
    );
  }

  Future<void> _markAllRead({
    required String uid,
    required List<ActivityNotification> unread,
  }) async {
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

/// Activity's rows: the safety notices from the team first, when there are
/// any, then the guest's activity by day.
class ActivityScreenBody extends StatelessWidget {
  const ActivityScreenBody({
    super.key,
    required this.data,
    required this.onOpen,
    this.failedId,
    this.notices = const <SafetyNotice>[],
    this.onAppeal,
    this.error,
  });

  final CatchData<NotificationsListState> data;

  /// Why Mark all read did not go through; it stands under the bar its button
  /// is in.
  final Object? error;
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
    return CatchDataBody<NotificationsListState>(
      // A page with no more than a notice from the team is not empty.
      data: switch (data) {
        CatchDataReady(:final value)
            when value.groups.isEmpty && notices.isEmpty =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.notifications,
              title: l10n.dashboardActivitySectionTitleNoNewActivity,
              message:
                  l10n.dashboardActivitySectionMessageNewCatchesBookingsAnd,
            ),
          ),
        final data => data,
      },
      sample: NotificationsListState.sample,
      sectionsBuilder: (state) => [
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.dashboard),
        if (notices.isNotEmpty)
          CatchSection(
            key: const ValueKey<String>('activity-safety-notices'),
            title: l10n.dashboardActivityFromCatch,
            dividers: CatchSectionPlacement.none,
            children: [
              for (final notice in notices)
                CatchNotice.inline(
                  key: ValueKey<String>('activity-safety-notice-${notice.id}'),
                  tone: CatchNoticeTone.warning,
                  title: notice.title,
                  body: [
                    notice.body,
                    if (notice.createdAt case final createdAt?)
                      AppTimeFormatters.monthDayYear(createdAt),
                  ].join('\n'),
                  actions: [
                    if (notice.canAppeal && appeal != null)
                      CatchNoticeAction(
                        label: l10n.dashboardActivityAppeal,
                        onPressed: () => appeal(notice),
                      ),
                  ],
                ),
            ],
          ),
        // The rows under their day: Today, Yesterday, This week, Earlier.
        for (final group in state.groups)
          CatchSection(
            title: group.label,
            children: [
              for (final row in group.rows) ...[
                if (row.id == failedId)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: l10n
                        .dashboardNotificationRouteUtilVisiblecopyCouldNotOpenThis,
                  ),
                NotificationRow(
                  type: row.type,
                  title: row.title,
                  time: row.timeLabel,
                  body: row.subtitle,
                  unread: row.isUnread,
                  onTap: row.route == null ? null : () => onOpen(row),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

enum _AppealField { text }

final _appealLimits = <_AppealField, CatchFieldLimits>{
  _AppealField.text:
      CatchContractConstraints.submitSafetyAppealCallablePayloadText.limits,
};
