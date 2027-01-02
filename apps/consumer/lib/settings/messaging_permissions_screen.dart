import 'package:catch_consumer_app/settings/messaging_permissions_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_safety/domain/messaging_permission.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MessagingPermissionsScreen extends ConsumerWidget {
  const MessagingPermissionsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => CatchRoot(
    child: CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: context.l10n.messagingPermissionsTitle,
        back: const CatchTopBarBack(),
      ),
      body: CatchAsyncBoundary<MessagingPermissionsState>(
        value: ref.watch(messagingPermissionsControllerProvider),
        retainDataOn: const {},
        onRetry: () => ref.invalidate(messagingPermissionsControllerProvider),
        loadingBuilder: (_) =>
            const MessagingPermissionsPageBody(data: CatchData.loading()),
        errorBuilder: (context, error, _, onRetry) =>
            MessagingPermissionsPageBody(
              data: catchDataFailed(
                context,
                error,
                failed: context.l10n.messagingPermissionsFailed,
                onRetry: onRetry,
              ),
            ),
        builder: (context, state) => MessagingPermissionsPageBody(
          data: CatchData.ready(state),
          onRefresh: () =>
              ref.invalidate(messagingPermissionsControllerProvider),
          onLoadMore: () => ref
              .read(messagingPermissionsControllerProvider.notifier)
              .loadMore(),
          onWithdraw: (permission) => ref
              .read(messagingPermissionsControllerProvider.notifier)
              .withdraw(state.uid, permission),
          onWithdrawPurpose: (permission, purpose) => ref
              .read(messagingPermissionsControllerProvider.notifier)
              .withdraw(state.uid, permission, purpose: purpose),
        ),
      ),
    ),
  );
}

class MessagingPermissionsPageBody extends StatelessWidget {
  const MessagingPermissionsPageBody({
    super.key,
    required this.data,
    this.onWithdraw,
    this.onWithdrawPurpose,
    this.onRefresh,
    this.onLoadMore,
  });
  final CatchData<MessagingPermissionsState> data;
  final ValueChanged<MessagingPermission>? onWithdraw;
  final void Function(MessagingPermission, MessagingPermissionPurpose)?
  onWithdrawPurpose;
  final VoidCallback? onRefresh;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<MessagingPermissionsState>(
      data: data,
      sample: MessagingPermissionsState.sample,
      lane: CatchPageBodySize.reading,
      sectionsBuilder: (state) {
        final error = state.error;
        final failure = error == null
            ? null
            : CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                title: state.failedKey == null
                    ? null
                    : l10n.messagingPermissionsStopFailed,
                body: appErrorMessage(error, l10n: l10n),
                actions: [
                  CatchNoticeAction(
                    label: l10n.messagingPermissionsRefresh,
                    onPressed: onRefresh,
                  ),
                ],
              );
        return [
          CatchText(l10n.messagingPermissionsDescription),
          for (final permission in [
            state.page.catchPermission,
            ...state.page.organizers,
          ])
            CatchStack(
              children: [
                CatchSection(
                  children: [
                    CatchFactRow(
                      key: ValueKey(permission.key),
                      label: permission.organizerId == null
                          ? l10n.messagingPermissionsCatch
                          : permission.organizerName ??
                                l10n.formProfilesOrganizerFallback,
                      value: [
                        _statusText(l10n, permission.effectiveStatus),
                        permission.organizerId == null
                            ? l10n.messagingPermissionsCatchHelp
                            : l10n.messagingPermissionsOrganizerHelp,
                      ].join('\n'),
                    ),
                    for (final purpose in MessagingPermissionPurpose.values)
                      if (permission.purposes[purpose]
                          case final decision?) ...[
                        if (state.failedKey ==
                            MessagingPermissionsState.keyFor(
                              permission,
                              purpose,
                            ))
                          ?failure,
                        CatchFactRow(
                          key: ValueKey('${permission.key}-${purpose.name}'),
                          label: switch (purpose) {
                            MessagingPermissionPurpose.eventOperations =>
                              l10n.messagingPermissionsOperations,
                            MessagingPermissionPurpose.marketing =>
                              permission.organizerId == null
                                  ? l10n.messagingPermissionsCatchMarketing
                                  : l10n.messagingPermissionsOrganizerMarketing,
                          },
                          value: _statusText(l10n, decision.status),
                          action:
                              decision.status !=
                                      MessagingPermissionStatus.optedIn ||
                                  onWithdrawPurpose == null
                              ? null
                              : CatchRowEndAction(
                                  key: ValueKey(
                                    'withdraw-${permission.key}-${purpose.name}',
                                  ),
                                  label: l10n.messagingPermissionsStopShort,
                                  semanticLabel:
                                      l10n.messagingPermissionsStopPurpose,
                                  busy:
                                      state.pendingKey ==
                                      MessagingPermissionsState.keyFor(
                                        permission,
                                        purpose,
                                      ),
                                  onPressed: () {
                                    if (state.busy) return;
                                    onWithdrawPurpose!(permission, purpose);
                                  },
                                ),
                        ),
                      ],
                  ],
                ),
                if (permission.effectiveStatus !=
                    MessagingPermissionStatus.optedOut) ...[
                  if (state.failedKey == permission.key) ?failure,
                  CatchButton(
                    key: ValueKey('withdraw-${permission.key}'),
                    label: l10n.messagingPermissionsStop,
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    status: state.pendingKey == permission.key
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: () {
                      if (!state.busy) onWithdraw?.call(permission);
                    },
                  ),
                ],
              ],
            ),
          if (state.failedKey == null) ?failure,
          if (state.page.nextCursor != null)
            CatchButton(
              label: l10n.messagingPermissionsMore,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: () {
                if (!state.busy) onLoadMore?.call();
              },
            ),
        ];
      },
    );
  }
}

String _statusText(AppLocalizations l10n, MessagingPermissionStatus status) =>
    switch (status) {
      MessagingPermissionStatus.optedIn => l10n.messagingPermissionsOn,
      MessagingPermissionStatus.optedOut => l10n.messagingPermissionsOff,
      MessagingPermissionStatus.unknown => l10n.messagingPermissionsUnknown,
    };
