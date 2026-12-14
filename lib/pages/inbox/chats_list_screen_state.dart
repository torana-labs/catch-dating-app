import 'package:catch_dating_app/pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/catch_async_state.dart';

class ChatsListScreenState {
  const ChatsListScreenState({
    required this.showSearchAction,
    required this.displayState,
  });

  factory ChatsListScreenState.fromAsync({
    required CatchAsyncState<ChatsListViewModel> viewModel,
    required CatchAsyncState<String?> uid,
    required String query,
  }) {
    final String? uidValue;
    final CatchAsyncState<ChatsListViewModel> effectiveViewModel;
    switch (uid.status) {
      case CatchAsyncStatus.data:
        uidValue = uid.value;
        effectiveViewModel = viewModel;
      case CatchAsyncStatus.error:
        uidValue = null;
        effectiveViewModel = CatchAsyncState<ChatsListViewModel>.error(
          uid.error!,
        );
      case CatchAsyncStatus.loading:
        uidValue = null;
        effectiveViewModel = const CatchAsyncState.loading();
    }
    final source = effectiveViewModel.status == CatchAsyncStatus.data
        ? effectiveViewModel.value
        : null;
    final normalizedQuery = query.trim();

    return ChatsListScreenState(
      showSearchAction:
          (source?.totalThreadCount ?? 0) > 0 || normalizedQuery.isNotEmpty,
      displayState: ChatsListDisplayState.fromAsync(
        viewModel: effectiveViewModel,
        uid: uidValue,
        query: normalizedQuery,
      ),
    );
  }

  final bool showSearchAction;
  final ChatsListDisplayState displayState;
}

enum ChatsListEmptyKind { noThreads, noSearchResults }

enum ChatsListRetryIntent { reloadViewModel }

sealed class ChatsListDisplayState {
  const ChatsListDisplayState();

  factory ChatsListDisplayState.fromAsync({
    required CatchAsyncState<ChatsListViewModel> viewModel,
    required String? uid,
    required String query,
  }) {
    return switch (viewModel.status) {
      CatchAsyncStatus.loading => const ChatsListLoading(),
      CatchAsyncStatus.error => ChatsListError(error: viewModel.error!),
      CatchAsyncStatus.data => ChatsListDisplayState.fromValue(
        source: viewModel.value!,
        uid: uid,
        query: query,
      ),
    };
  }

  factory ChatsListDisplayState.fromValue({
    required ChatsListViewModel source,
    required String? uid,
    required String query,
  }) {
    final searchedValue = source.filterByQuery(query);
    if (searchedValue.isEmpty || uid == null) {
      return ChatsListEmpty(
        kind: _emptyKindFor(
          query: query,
          source: source,
          searched: searchedValue,
        ),
      );
    }
    return ChatsListContent(viewModel: searchedValue);
  }

  static ChatsListEmptyKind _emptyKindFor({
    required String query,
    required ChatsListViewModel source,
    required ChatsListViewModel searched,
  }) {
    if (query.isNotEmpty &&
        searched.visibleThreadCount == 0 &&
        source.totalThreadCount > 0) {
      return ChatsListEmptyKind.noSearchResults;
    }
    return ChatsListEmptyKind.noThreads;
  }
}

final class ChatsListLoading extends ChatsListDisplayState {
  const ChatsListLoading();
}

final class ChatsListError extends ChatsListDisplayState {
  const ChatsListError({
    required this.error,
    this.retryIntent = ChatsListRetryIntent.reloadViewModel,
  });

  final Object error;
  final ChatsListRetryIntent retryIntent;
}

final class ChatsListEmpty extends ChatsListDisplayState {
  const ChatsListEmpty({required this.kind});

  final ChatsListEmptyKind kind;
}

final class ChatsListContent extends ChatsListDisplayState {
  const ChatsListContent({required this.viewModel});

  final ChatsListViewModel viewModel;
}
