import 'dart:async';

import 'package:catch_forms/data/read_models/host_form_new_response_count.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_host_app/forms/forms_body.dart';
import 'package:catch_host_app/forms/forms_filter_sheet.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The People tab's Forms view: the organizer's forms, newest first.
///
/// The People screen resolves the signed-in manager and the organizer and
/// draws this view under its header and switcher. It reads the forms
/// directory once per account (a new account never sees the last one's
/// rows), narrowed to the search and filters it keeps, and turns the body's
/// callbacks into navigation.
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
  String _search = '';

  /// [_search] once typing pauses: each new search opens its own listener.
  String _query = '';
  Timer? _typing;
  HostFormPurpose? _purpose;
  HostFormLifecycleStatus? _status;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    setState(() => _search = value);
    _typing?.cancel();
    _typing = Timer(CatchMotion.searchDebounce, () {
      if (mounted) setState(() => _query = _search.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final organizer = widget.organizer;
    final request = HostFormListRequest(
      organizerId: organizer.id,
      accountUid: uid,
      statuses: switch (_status) {
        final status? => {status},
        null => HostFormLifecycleStatus.values.toSet(),
      },
      purposes: {?_purpose},
      query: _query.isEmpty ? null : _query,
    );
    final scope = (uid: uid, accountGeneration: 0, request: request);
    final directory = _directory(scope);
    final value = directory.value;
    return HostFormsBody(
      failed: directory.hasError && value == null
          ? catchDataFailed(
              context,
              directory.error!,
              failed: context.l10n.hostFormsLoadFailed,
              errorContext: AppErrorContext.forms,
              onRetry: () {
                ref
                    .read(
                      hostFormsDirectoryControllerProvider(request).notifier,
                    )
                    .retry();
                ref.invalidate(hostFormsAccountDirectoryProvider(scope));
              },
            )
          : null,
      state: value == null
          ? HostFormsState.loading(
              search: _search,
              purpose: _purpose,
              formStatus: _status,
            )
          : HostFormsState(
              status: HostFormsStatus.content,
              search: _search,
              purpose: _purpose,
              formStatus: _status,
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
      onSearch: _onSearch,
      onFilters: () => unawaited(_openFilters()),
      onOpenForm: (form) => _openForm(context, form),
      onCreate: () => openHostNewForm(context, organizer.id),
      onLoadMore: () => unawaited(
        ref
            .read(hostFormsDirectoryControllerProvider(request).notifier)
            .loadMore(),
      ),
    );
  }

  /// A tapped choice shows at once in the sheet and in the list behind it.
  Future<void> _openFilters() => showCatchBottomSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        void apply(VoidCallback change) {
          if (!mounted) return;
          setState(change);
          setSheetState(() {});
        }

        return HostFormsFilterSheet(
          purpose: _purpose,
          status: _status,
          onPurpose: (purpose) => apply(() => _purpose = purpose),
          onStatus: (status) => apply(() => _status = status),
          onDone: () => Navigator.of(sheetContext).pop(),
        );
      },
    ),
  );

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
