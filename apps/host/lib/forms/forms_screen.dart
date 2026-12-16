import 'dart:async';

import 'package:catch_dating_app/contexts/forms/data/read_models/host_form_new_response_count.dart';
import 'package:catch_dating_app/contexts/forms/domain/forms/host_form_configuration.dart';
import 'package:catch_dating_app/contexts/forms/domain/forms/host_form_summary.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_host_app/forms/forms_body.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The People tab's Forms view: the organizer's forms, newest first.
///
/// The People screen resolves the signed-in manager and the organizer and
/// draws this view under its header and switcher. It reads the forms
/// directory once per account (a new account never sees the last one's
/// rows) and turns the body's callbacks into navigation.
class HostFormsDirectoryBody extends ConsumerStatefulWidget {
  const HostFormsDirectoryBody({
    super.key,
    required this.uid,
    required this.organizer,
  });

  final String uid;
  final Organizer organizer;

  @override
  ConsumerState<HostFormsDirectoryBody> createState() =>
      _HostFormsDirectoryBodyState();
}

class _HostFormsDirectoryBodyState
    extends ConsumerState<HostFormsDirectoryBody> {
  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final organizer = widget.organizer;
    final request = HostFormListRequest(
      organizerId: organizer.id,
      accountUid: uid,
      statuses: HostFormLifecycleStatus.values.toSet(),
    );
    final scope = (uid: uid, accountGeneration: 0, request: request);
    final directory = _directory(scope);
    final value = directory.value;
    if (directory.hasError && value == null) {
      return CatchLocalizedErrorState(
        directory.error!,
        context: AppErrorContext.forms,
        onRetry: () {
          ref
              .read(hostFormsDirectoryControllerProvider(request).notifier)
              .retry();
          ref.invalidate(hostFormsAccountDirectoryProvider(scope));
        },
      );
    }
    return HostFormsBody(
      state: value == null
          ? const HostFormsState.loading()
          : HostFormsState(
              status: HostFormsStatus.content,
              forms: value.forms,
              newResponseCounts: {
                for (final form in value.forms)
                  if (catchAsyncStateFromAsyncValue(
                        ref.watch(
                          hostFormNewResponseCountProvider(
                            organizerId: organizer.id,
                            formId: form.formId,
                          ),
                        ),
                      ).value
                      case final int count)
                    form.formId: count,
              },
              canLoadMore: value.canLoadMore,
              loadingMore: value.loadingMore,
              loadMoreError: value.loadMoreError,
            ),
      onOpenForm: (form) => _openForm(context, form),
      onCreate: () => openHostNewForm(context, organizer.id),
      onLoadMore: () => unawaited(
        ref
            .read(hostFormsDirectoryControllerProvider(request).notifier)
            .loadMore(),
      ),
    );
  }

  /// The forms directory once the account gate has refreshed it for this
  /// manager; the directory controller then owns paging.
  CatchAsyncState<HostFormsDirectoryState> _directory(
    HostFormAccountDirectoryScope scope,
  ) {
    final gate = catchAsyncStateFromAsyncValue(
      ref.watch(hostFormsAccountDirectoryProvider(scope)),
    );
    return gate.isSettledData
        ? catchAsyncStateFromAsyncValue(
            ref.watch(hostFormsDirectoryControllerProvider(scope.request)),
          )
        : gate;
  }

  void _openForm(BuildContext context, HostFormSummary form) =>
      context.pushNamed(
        Routes.hostFormBuilderScreen.name,
        pathParameters: {'formId': form.formId},
        queryParameters: {'organizerId': form.organizerId},
      );
}

/// Starts a new form from the templates.
void openHostNewForm(BuildContext context, String organizerId) =>
    context.pushNamed(
      Routes.hostFormTemplatesScreen.name,
      queryParameters: {'organizerId': organizerId},
    );
