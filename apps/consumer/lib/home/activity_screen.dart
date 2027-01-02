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
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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
    final noticesState = uid == null
        ? const CatchAsyncState<List<SafetyNotice>>.data([])
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchSafetyNoticesProvider(uid)),
          );
    final notices = noticesState.value;
    final markAllReadMutation = ref.watch(
      ActivityController.markAllReadMutation,
    );
    final now = DateTime.now();
    final state = NotificationsListState(
      notificationsAsync == null
          ? const []
          : catchAsyncStateFromAsyncValue(notificationsAsync).value ?? const [],
      now: now,
      l10n: context.l10n,
      markingAllRead: markAllReadMutation.isPending,
    );

    final AsyncValue<List<ActivityNotification>?> value;
    if (notificationsAsync == null) {
      // Until the guest is known, their sign-in stands for the list.
      value = switch (uidAsync) {
        AsyncData() => const AsyncData(null),
        AsyncError(:final error, :final stackTrace) => AsyncError(
          error,
          stackTrace,
        ),
        AsyncLoading() => const AsyncLoading(),
      };
    } else if (notificationsAsync is AsyncData &&
        state.groups.isEmpty &&
        notices == null &&
        noticesState.error == null) {
      // Nobody can say there is nothing new before the notices are read.
      value = const AsyncLoading();
    } else {
      value = notificationsAsync;
    }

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
        body: ActivityScreenBody(
          value: value,
          errorContext: uid == null
              ? AppErrorContext.auth
              : AppErrorContext.dashboard,
          onRetry: () => uid == null
              ? ref.invalidate(uidProvider)
              : ref.invalidate(watchActivityNotificationsProvider(uid)),
          onSignIn: () =>
              context.go(signInLocation(from: Routes.notificationsScreen.path)),
          onFindEvents: () => context.go(Routes.exploreScreen.path),
          now: now,
          markingAllRead: markAllReadMutation.isPending,
          notices: notices ?? const [],
          noticesError: noticesState.error,
          onRetryNotices: () {
            if (uid != null) ref.invalidate(watchSafetyNoticesProvider(uid));
          },
          error: failedMutationError(markAllReadMutation),
          failedId: _failedId,
          onAppeal: (notice) => unawaited(_appeal(notice)),
          onOpen: _openNotification,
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
    required this.value,
    required this.now,
    required this.onRetry,
    required this.onSignIn,
    required this.onFindEvents,
    required this.onOpen,
    this.errorContext = AppErrorContext.dashboard,
    this.markingAllRead = false,
    this.failedId,
    this.notices = const <SafetyNotice>[],
    this.noticesError,
    this.onRetryNotices,
    this.onAppeal,
    this.error,
  });

  /// What the guest was told, newest first; null while nobody is signed in.
  final AsyncValue<List<ActivityNotification>?> value;
  final DateTime now;
  final bool markingAllRead;

  /// Which read failed: the list, or who is signed in.
  final AppErrorContext errorContext;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;
  final VoidCallback onFindEvents;

  /// Why Mark all read did not go through; it stands under the bar its button
  /// is in.
  final Object? error;
  final ValueChanged<NotificationRowDisplay> onOpen;

  /// The notification whose page did not open.
  final String? failedId;

  /// Safety notices from the team, newest first; none hides the section.
  final List<SafetyNotice> notices;

  /// Why the notices did not load; the page then never says there is nothing.
  final Object? noticesError;
  final VoidCallback? onRetryNotices;

  /// Appeals the decision a notice is about; null hides Appeal.
  final ValueChanged<SafetyNotice>? onAppeal;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appeal = onAppeal;
    return CatchAsyncBody<List<ActivityNotification>?>(
      value: value,
      failed: l10n.dashboardActivitySectionTitleActivityUnavailable,
      errorContext: errorContext,
      onRetry: onRetry,
      emptyBuilder: (notifications) {
        if (notifications == null) {
          return CatchEmptyState(
            icon: CatchIcons.notifications,
            title: l10n.dashboardActivitySectionTitleNoActivityYet,
            message: l10n.dashboardActivitySectionMessageSignInAndBook,
            actions: [
              CatchButton(label: l10n.sharedActionSignIn, onPressed: onSignIn),
            ],
          );
        }
        // A page with no more than a notice from the team is not empty.
        if (notices.isNotEmpty ||
            noticesError != null ||
            notifications.any((row) => row.isVisibleInActivity)) {
          return null;
        }
        return CatchEmptyState(
          icon: CatchIcons.notifications,
          title: l10n.dashboardActivitySectionTitleNoNewActivity,
          message: l10n.dashboardActivitySectionMessageNewCatchesBookingsAnd,
          actions: [
            CatchButton(
              label: l10n.sharedActionFindEvents,
              onPressed: onFindEvents,
            ),
          ],
        );
      },
      sample: [
        for (var index = 0; index < 4; index += 1)
          ActivityNotification(
            id: 'sample-$index',
            uid: '',
            type: ActivityNotificationType.eventReminder,
            title: CatchSkeleton.sampleRecordTitle,
            body: CatchSkeleton.sampleDescriptionText,
            createdAt: now,
            readAt: now,
          ),
      ],
      sectionsBuilder: (notifications) => [
        if (error case final error?)
          CatchLocalizedErrorBanner(
            error,
            title: l10n.dashboardActivityMarkReadFailed,
            context: AppErrorContext.dashboard,
          ),
        if (noticesError case final error?)
          CatchLocalizedErrorBanner(
            error,
            title: l10n.dashboardActivityNoticesFailed,
            context: AppErrorContext.dashboard,
            onRetry: onRetryNotices,
          ),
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
        for (final group in NotificationsListState(
          notifications ?? const [],
          now: now,
          l10n: l10n,
          markingAllRead: markingAllRead,
        ).groups)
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
