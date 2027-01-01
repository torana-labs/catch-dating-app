import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/chat/chat_screen.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_pages/inbox/chats_list_celebration_controller.dart';
import 'package:catch_pages/inbox/chats_list_screen_state.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_pages/inbox/widgets/chat_conversations_list.dart';
import 'package:catch_pages/inbox/widgets/chats_empty_state.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The two views of Chats.
enum ChatsView { people, groups }

/// Where Chats keeps its view: `view`, People when the link names none. A
/// switch drops the rest of the link.
const chatsRouteView = RouteView<ChatsView>(
  key: 'view',
  values: ChatsView.values,
  home: ChatsView.people,
  keeps: {},
);

/// The view a link names; People when it names none or an unknown one.
ChatsView chatsViewFromName(String? name) =>
    chatsRouteView.parse(name) ?? ChatsView.people;

/// The Chats tab: People (the one-to-one conversations with people the
/// guest met) and Groups (the event groups they are in), switched in place
/// under one header like every other multi-view screen. The view lives in
/// the link (`?view=`).
///
/// On a phone a row opens its conversation as its own screen. On a wider
/// window each view keeps its list on the left and the open conversation
/// beside it, with "Pick a chat" until one is chosen.
class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({super.key, this.view = ChatsView.people});

  /// The view the link names.
  final ChatsView view;

  @override
  ConsumerState<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends ConsumerState<ChatsListScreen> {
  /// The conversation open beside each view's list on a wider window.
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
    // A count beside the groups heading: hidden until the directory answers.
    final groupCount = catchAsyncStateFromAsyncValue(
      ref.watch(eventChatDirectoryProvider),
    ).value?.length;
    return CatchRoot(
      // The size class is read below the root that measures the window.
      child: Builder(
        builder: (context) {
          final l = context.l10n;
          final split =
              CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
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
          final noChats = ChatsEmptyState(
            actions: [
              CatchButton(
                label: l.sharedActionFindEvents,
                onPressed: () => context.go(Routes.exploreScreen.path),
              ),
            ],
          );
          // People: loading rows, the error, the empty state or the rows.
          final Widget people = switch (screenState.displayState) {
            // With nothing to search, the empty state is centred in the
            // view, as the Groups view's is.
            ChatsListEmpty(kind: ChatsListEmptyKind.noThreads)
                when search == null =>
              noChats,
            final display => CatchPageBody.screen(
              children: [
                ?search,
                switch (display) {
                  ChatsListLoading() => CatchSkeleton.content(
                    child: CatchSection(
                      children: [
                        for (var row = 0; row < 4; row++)
                          CatchIndexRow(
                            leading: CatchAvatar.system(
                              size: CatchAvatarSize.md,
                              name: l.chatsViewPeople,
                            ),
                            title: l.chatsViewPeople,
                            subtitle: l.chatsEmptyStateNoCatchesTitle,
                            onTap: null,
                            end: const CatchRowEnd.none(),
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
                    ChatsListEmptyKind.noThreads => noChats,
                  },
                  ChatsListContent(:final viewModel) => ChatConversationsList(
                    matches: [
                      ...viewModel.newMatches,
                      ...viewModel.conversations,
                    ],
                    selectedMatchId: split ? _matchId : null,
                    onThreadSelected: (preview) =>
                        _openPerson(preview.matchId, split: split),
                  ),
                },
              ],
            ),
          };
          final groups = EventChatDirectorySection(
            selectedEventId: split ? _eventId : null,
            onSelected: (eventId) => _openGroup(eventId, split: split),
          );
          final peopleCount = switch (screenState.displayState) {
            ChatsListContent(:final viewModel) => viewModel.visibleThreadCount,
            _ => null,
          };
          // On a wider window each view's list keeps its open conversation
          // beside it, or "Pick a chat" until one is chosen.
          final pick = CatchEmptyState(
            key: const ValueKey<String>('chats-pick'),
            icon: CatchIcons.chat,
            title: l.chatsPickTitle,
            message: l.chatsPickBody,
          );
          return CatchViewScreen<ChatsView>(
            key: const ValueKey<String>('chats-screen'),
            label: l.chatsViewsLabel,
            selected: widget.view,
            onSelected: (view) =>
                switchRouteView(context, chatsRouteView, view),
            topBar: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: l.consumerChatsTitle,
            ),
            // The frame scrolls a list alone; split, the list and the
            // conversation beside it each scroll in their own pane.
            views: split
                ? [
                    CatchScreenView.fixed(
                      value: ChatsView.people,
                      label: l.chatsViewPeople,
                      count: peopleCount == 0 ? null : peopleCount,
                      body: CatchPaneLayout(
                        pattern: CatchPaneLayoutMode.listDetail,
                        detailOpen: _matchId != null,
                        children: [
                          CatchPane(child: people),
                          switch (_matchId) {
                            final matchId? => ChatScreen(
                              key: ValueKey<String>('chats-detail-$matchId'),
                              matchId: matchId,
                              embedded: true,
                            ),
                            null => CatchPane(child: pick),
                          },
                        ],
                      ),
                    ),
                    CatchScreenView.fixed(
                      value: ChatsView.groups,
                      label: l.chatsViewGroups,
                      count: groupCount == 0 ? null : groupCount,
                      body: CatchPaneLayout(
                        pattern: CatchPaneLayoutMode.listDetail,
                        detailOpen: _eventId != null,
                        children: [
                          CatchPane(child: groups),
                          switch (_eventId) {
                            final eventId? => EventChatScreen(
                              key: ValueKey<String>('chats-detail-$eventId'),
                              eventId: eventId,
                              embedded: true,
                            ),
                            null => CatchPane(child: pick),
                          },
                        ],
                      ),
                    ),
                  ]
                : [
                    CatchScreenView(
                      value: ChatsView.people,
                      label: l.chatsViewPeople,
                      count: peopleCount == 0 ? null : peopleCount,
                      body: people,
                    ),
                    CatchScreenView(
                      value: ChatsView.groups,
                      label: l.chatsViewGroups,
                      count: groupCount == 0 ? null : groupCount,
                      body: groups,
                    ),
                  ],
          );
        },
      ),
    );
  }

  void _openPerson(String matchId, {required bool split}) {
    if (split) {
      setState(() => _matchId = matchId);
      return;
    }
    context.goNamed(
      Routes.chatScreen.name,
      pathParameters: {'matchId': matchId},
    );
  }

  void _openGroup(String eventId, {required bool split}) {
    if (split) {
      setState(() => _eventId = eventId);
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
