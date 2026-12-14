import 'package:catch_dating_app/chats/presentation/inbox/event_chat_directory_section.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_screen_state.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_view_model.dart';
import 'package:catch_dating_app/pages/inbox/widgets/chats_list.dart';
import 'package:catch_dating_app/pages/inbox/widgets/chats_sliver_header.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({
    super.key,
    this.initialScope = ConsumerChatScope.events,
  });
  final ConsumerChatScope initialScope;

  @override
  ConsumerState<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends ConsumerState<ChatsListScreen> {
  late ConsumerChatScope _scope = widget.initialScope;

  @override
  Widget build(BuildContext context) {
    final uidAsync = ref.watch(uidProvider);
    final showEvents = _scope == ConsumerChatScope.events;
    final viewModelAsync = showEvents
        ? const AsyncLoading<ChatsListViewModel>()
        : ref.watch(chatsListViewModelProvider);
    final searchValue = ref.watch(chatSearchQueryProvider);
    final query = searchValue.trim();
    final screenState = ChatsListScreenState.fromAsync(
      viewModel: _catchAsyncState(viewModelAsync),
      uid: _catchAsyncState(uidAsync),
      query: query,
    );

    return CatchRootScreenScaffold.fullBleed(
      title: ChatsBrowseHeader(
        showSearchAction: !showEvents && screenState.showSearchAction,
        searchValue: showEvents ? '' : searchValue,
        onSearchChanged: ref.read(chatSearchQueryProvider.notifier).setQuery,
        consumerScope: _scope,
        onConsumerScopeChanged: (scope) => setState(() => _scope = scope),
      ),
      children: [
        if (showEvents)
          const EventChatDirectorySection()
        else
          ChatsList(
            displayState: screenState.displayState,
            onThreadSelected: _openChatThread,
          ),
      ],
    );
  }

  void _openChatThread(ChatThreadPreview preview) {
    context.goNamed(
      Routes.chatScreen.name,
      pathParameters: {'matchId': preview.matchId},
    );
  }
}

CatchAsyncState<T> _catchAsyncState<T>(AsyncValue<T> value) {
  return catchAsyncStateFromAsyncValue(value);
}
