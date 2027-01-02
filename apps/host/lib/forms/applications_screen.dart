import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/applications_body.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Applications: everyone waiting for a decision, across every form.
///
/// Today's Review applications opens it. It reads the answers still new and
/// the ones being reviewed as two live lists and shows them as one, under
/// their forms; opening a person keeps their place in their list, so their
/// page can step to the next one.
class HostApplicationsScreen extends ConsumerWidget {
  const HostApplicationsScreen({
    super.key,
    required this.organizerId,
    this.now,
  });

  final String organizerId;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  static const _waiting = [
    HostApplicationReviewStatus.submitted,
    HostApplicationReviewStatus.inReview,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final actor = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = actor.isSettledData ? actor.value : null;
    final requests = [
      if (uid != null)
        for (final status in _waiting)
          HostFormResponseListRequest(
            organizerId: organizerId,
            accountUid: uid,
            includeApplications: true,
            reviewStatus: status,
            oldestFirst: true,
          ),
    ];
    final reads = [
      for (final request in requests)
        (
          request: request,
          read: catchAsyncStateFromAsyncValue(
            ref.watch(hostFormResponsesControllerProvider(request)),
          ),
        ),
    ];
    final pages = [for (final (:read, request: _) in reads) ?read.value];
    final failed = reads
        .where((each) => each.read.error != null && each.read.value == null)
        .firstOrNull;
    final state = pages.length < _waiting.length
        ? null
        : HostApplicationsState.of(
            pages.expand((page) => page.inboxEntries),
            canLoadMore: pages.any((page) => page.canLoadMore),
            loadingMore: pages.any((page) => page.loadingMore),
            loadMoreFailed: pages.any((page) => page.loadMoreError != null),
          );
    final total = state?.total;
    final body = HostApplicationsBody(
      data: actor.isSettledData && uid == null
          ? CatchData.failed(
              CatchErrorState(
                icon: CatchIcons.locked,
                title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
                message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
                actions: [
                  CatchButton(
                    label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
                    onPressed: () => hostSwitchTo(context, Routes.authScreen),
                  ),
                ],
              ),
            )
          : failed != null
          ? catchDataFailed(
              context,
              failed.read.error!,
              failed: l10n.hostApplicationsUnavailable,
              errorContext: AppErrorContext.formResponses,
              onRetry: () {
                for (final (:read, :request) in reads) {
                  if (read.error == null) continue;
                  ref
                      .read(
                        hostFormResponsesControllerProvider(request).notifier,
                      )
                      .retry();
                }
              },
            )
          : state == null
          ? const CatchData.loading()
          : CatchData.ready(state),
      now: now ?? DateTime.now(),
      onOpen: (entry) {
        for (final (:read, :request) in reads) {
          final index =
              read.value?.inboxEntries.indexWhere(
                (item) => item.entryId == entry.entryId,
              ) ??
              -1;
          if (index < 0) continue;
          _open(
            context,
            entry,
            HostResponsesQueue(
              request: request,
              entryId: entry.entryId,
              index: index,
            ),
          );
          return;
        }
      },
      onLoadMore: () {
        for (final (:read, :request) in reads) {
          if (!(read.value?.canLoadMore ?? false)) continue;
          unawaited(
            ref
                .read(hostFormResponsesControllerProvider(request).notifier)
                .loadMore(),
          );
        }
      },
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-applications-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostApplicationsTitle,
          status: total == null || total == 0
              ? null
              : l10n.hostApplicationsWaiting(count: total),
          back: CatchTopBarBack(label: l10n.hostFormsBack),
        ),
        body: body,
      ),
    );
  }

  void _open(
    BuildContext context,
    HostFormInboxEntry entry,
    HostResponsesQueue queue,
  ) {
    final application = entry.application;
    if (application == null) return;
    unawaited(
      context.pushNamed(
        Routes.hostApplicationDetailScreen.name,
        pathParameters: {'applicationId': application.applicationId},
        queryParameters: {'organizerId': organizerId},
        extra: queue,
      ),
    );
  }
}
