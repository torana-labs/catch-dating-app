import 'dart:async';

import 'package:catch_dating_app/chats/presentation/inbox/event_chat_directory_section.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/pages/chat/chat_screen.dart';
import 'package:catch_dating_app/pages/chat/event_chat_screen.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_celebration_controller.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_screen_state.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_view_model.dart';
import 'package:catch_dating_app/pages/inbox/widgets/chat_conversations_list.dart';
import 'package:catch_dating_app/pages/inbox/widgets/chats_empty_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Chats tab: the people the guest met and the event groups they are in,
/// on one page.
///
/// On a phone a row opens its conversation as its own screen. On a wider
/// window the list stays on the left and the open conversation sits beside
/// it, with "Pick a chat" until one is chosen.
class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({super.key});

  @override
  ConsumerState<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends ConsumerState<ChatsListScreen> {
  /// The conversation open beside the list on a wider window.
  String? _matchId, _eventId;

  @override
  Widget build(BuildContext context) {
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    if (uid != null) {
      ref.listen(watchMatchesForUserProvider(uid), (previous, next) {
        const ChatsListCelebrationController().showNewMatchCelebrations(
          context: context,
          uid: uid,
          previous: previous,
          next: next,
          isHostApp: AppConfig.appRole.isHost,
        );
      });
    }
    final searchValue = ref.watch(chatSearchQueryProvider);
    final screenState = ChatsListScreenState.fromAsync(
      viewModel: catchAsyncStateFromAsyncValue(
        ref.watch(chatsListViewModelProvider),
      ),
      uid: catchAsyncStateFromAsyncValue(ref.watch(uidProvider)),
      query: searchValue.trim(),
    );
    return CatchRoot(
      // The size class is read below the root that measures the window.
      child: Builder(
        builder: (context) {
          final l = context.l10n;
          final split =
              CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
          // People you met: loading rows, the error, an empty state or rows.
          final people = switch (screenState.displayState) {
            ChatsListLoading() => CatchSkeleton.content(
              child: CatchSection(
                title: l.chatsPeopleYouMet,
                children: [
                  for (var row = 0; row < 4; row++)
                    CatchIndexRow(
                      leading: CatchAvatar.system(
                        size: CatchAvatarSize.md,
                        name: l.chatsPeopleYouMet,
                      ),
                      title: l.chatsPeopleYouMet,
                      subtitle: l.chatsEmptyStateNoCatchesTitle,
                      density: CatchIndexRowSize.regular,
                      onTap: null,
                    ),
                ],
              ),
            ),
            ChatsListError(:final error) => CatchLocalizedErrorState(
              error,
              context: AppErrorContext.chat,
              mode: CatchErrorStateMode.inline,
              onRetry: () => ref.retryFailedReads(
                error,
                composition: chatsListViewModelProvider,
              ),
            ),
            ChatsListEmpty(:final kind) => switch (kind) {
              ChatsListEmptyKind.noSearchResults =>
                const ChatsEmptyState.noSearchResults(),
              ChatsListEmptyKind.noThreads => const ChatsEmptyState(),
            },
            ChatsListContent(:final viewModel) => ChatConversationsList(
              title: l.chatsPeopleYouMet,
              note: '${viewModel.visibleThreadCount}',
              matches: [...viewModel.newMatches, ...viewModel.conversations],
              selectedMatchId: split ? _matchId : null,
              onThreadSelected: (preview) =>
                  _openPerson(preview.matchId, split: split),
            ),
          };
          final groups = EventChatDirectorySection(
            selectedEventId: split ? _eventId : null,
            onSelected: (eventId) => _openGroup(eventId, split: split),
          );
          final search = screenState.showSearchAction || searchValue.isNotEmpty
              ? CatchSearchField(
                  key: const ValueKey<String>('chats-search'),
                  copy: catchSearchFieldCopy(l),
                  value: searchValue,
                  contract: CatchContractConstraints
                      .mobileFormStateChatsInboxSearchQuery,
                  placeholder: l.sharedSearchByNameHint,
                  semanticLabel: l.consumerSearchChatsAction,
                  onChanged: ref
                      .read(chatSearchQueryProvider.notifier)
                      .setQuery,
                )
              : null;
          // The desktop board leads with the groups, the phone with people.
          final list = CatchPageBody.screen(
            variant: split
                ? CatchPageBodyVariant.fixed
                : CatchPageBodyVariant.scrolling,
            children: [
              ?search,
              if (split) ...[groups, people] else ...[people, groups],
            ],
          );
          return CatchScreen(
            key: const ValueKey<String>('chats-screen'),
            bodyScrolls: !split,
            topBar: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: l.consumerChatsTitle,
            ),
            body: split
                ? CatchPaneLayout(
                    pattern: CatchPaneLayoutMode.listDetail,
                    detailOpen: _matchId != null || _eventId != null,
                    children: [
                      CatchScrollView(primary: false, child: list),
                      switch ((_matchId, _eventId)) {
                        (final matchId?, _) => ChatScreen(
                          key: ValueKey<String>('chats-detail-$matchId'),
                          matchId: matchId,
                          embedded: true,
                        ),
                        (_, final eventId?) => EventChatScreen(
                          key: ValueKey<String>('chats-detail-$eventId'),
                          eventId: eventId,
                          embedded: true,
                        ),
                        _ => CatchScrollView(
                          primary: false,
                          child: CatchPageBody(
                            child: CatchEmptyState(
                              key: const ValueKey<String>('chats-pick'),
                              icon: CatchIcons.chat,
                              title: l.chatsPickTitle,
                              message: l.chatsPickBody,
                            ),
                          ),
                        ),
                      },
                    ],
                  )
                : list,
          );
        },
      ),
    );
  }

  void _openPerson(String matchId, {required bool split}) {
    if (split) {
      setState(() {
        _matchId = matchId;
        _eventId = null;
      });
      return;
    }
    context.goNamed(
      Routes.chatScreen.name,
      pathParameters: {'matchId': matchId},
    );
  }

  void _openGroup(String eventId, {required bool split}) {
    if (split) {
      setState(() {
        _eventId = eventId;
        _matchId = null;
      });
      return;
    }
    unawaited(
      context.pushNamed(
        Routes.eventChatScreen.name,
        pathParameters: {'eventId': eventId},
      ),
    );
  }
}
