import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/data/suvbot_repository.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_messaging/domain/suvbot_action_item.dart';
import 'package:catch_pages/chat/chat_controller.dart';
import 'package:catch_pages/chat/chat_conversation_context.dart';
import 'package:catch_pages/chat/chat_read_marker_controller.dart';
import 'package:catch_pages/chat/chat_retry_controller.dart';
import 'package:catch_pages/chat/chat_route_state.dart';
import 'package:catch_pages/chat/chat_route_view_model.dart';
import 'package:catch_pages/chat/chat_thread_action_controller.dart';
import 'package:catch_pages/chat/host_chat_screen_state.dart';
import 'package:catch_pages/chat/suvbot_controller.dart';
import 'package:catch_pages/chat/widgets/chat_input.dart';
import 'package:catch_pages/chat/widgets/chat_loading_body.dart';
import 'package:catch_pages/chat/widgets/chat_message_list.dart';
import 'package:catch_pages/chat/widgets/chat_share_card.dart';
import 'package:catch_pages/chat/widgets/chat_thread_state_body.dart';
import 'package:catch_pages/chat/widgets/suvbot_dock.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_safety/parts/block_user_dialog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    required this.matchId,
    this.otherProfile,
    this.initialDraftText,
    this.onDraftChanged,
    this.embedded = false,
  });

  final String matchId;
  final PublicProfile? otherProfile;
  final String? initialDraftText;
  final ValueChanged<String>? onDraftChanged;

  /// Drawn as the detail pane beside the Chats list: a pane header in place
  /// of the top bar, and no screen of its own.
  final bool embedded;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  late final TextEditingController _textController;
  late final ChatReadMarkerController _readMarkerController;
  final _scroll = CatchMessageListController();

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialDraftText);
    _textController.addListener(_notifyDraftChanged);
    _readMarkerController = ChatReadMarkerController.fromReader(
      conversationId: widget.matchId,
      read: ref.read,
    );
    _resetUnread(ref.read(uidProvider).value);
  }

  @override
  void dispose() {
    _readMarkerController.markOnDispose();
    _textController.removeListener(_notifyDraftChanged);
    _textController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _notifyDraftChanged() =>
      widget.onDraftChanged?.call(_textController.text);

  /// Another try starts with the last failure gone.
  void _forgetFailure() {
    for (final mutation in [
      ChatController.sendMessageMutation(widget.matchId),
      ChatController.sendImageMutation(widget.matchId),
      ChatController.blockUserMutation(widget.matchId),
    ]) {
      if (ref.read(mutation).hasError) mutation.reset(ref);
    }
  }

  void _resetUnread(String? uid, {bool force = false}) {
    _readMarkerController.markForUid(uid, force: force);
  }

  ChatThreadActionController get _threadActionController =>
      ChatThreadActionController(
        safetyRunner: RiverpodChatSafetyActionRunner(
          ref: ref,
          matchId: widget.matchId,
        ),
      );

  ChatRetryController get _retryController =>
      ChatRetryController(ref: ref, matchId: widget.matchId);

  Future<void> _send() async {
    final uid = ref.read(uidProvider).value;
    final text = _textController.text.trim();
    final sendMutation = ref.read(
      ChatController.sendMessageMutation(widget.matchId),
    );
    if (text.isEmpty || sendMutation.isPending || uid == null) return;

    _forgetFailure();
    try {
      await ChatController.sendMessageMutation(widget.matchId).run(ref, (
        tx,
      ) async {
        await tx
            .get(chatControllerProvider.notifier)
            .sendMessage(matchId: widget.matchId, senderId: uid, text: text);
      });
    } catch (_) {
      return;
    }

    if (mounted && _textController.text.trim() == text) {
      _textController.clear();
    }

    unawaited(_scroll.showNewest());
  }

  Future<void> _runSuvbotAction(SuvbotActionItem action) async {
    if (ref.read(SuvbotController.requestMutation).isPending) return;

    try {
      await SuvbotController.requestMutation.run(ref, (tx) async {
        await tx
            .get(suvbotControllerProvider.notifier)
            .requestAction(actionId: action.id);
      });
    } catch (_) {
      return;
    }
  }

  Future<void> _runSuvbotTextAction(
    SuvbotActionItem action,
    String text,
  ) async {
    if (ref.read(SuvbotController.requestMutation).isPending) return;

    try {
      await SuvbotController.requestMutation.run(ref, (tx) async {
        await tx
            .get(suvbotControllerProvider.notifier)
            .requestAction(actionId: action.id, text: text);
      });
    } catch (_) {
      return;
    }
  }

  Future<void> _sendImage() async {
    if (isSuvbotConversation(matchId: widget.matchId)) return;

    final uid = ref.read(uidProvider).value;
    final imageMutation = ref.read(
      ChatController.sendImageMutation(widget.matchId),
    );
    if (imageMutation.isPending || uid == null) return;

    _forgetFailure();
    try {
      await ChatController.sendImageMutation(widget.matchId).run(ref, (
        tx,
      ) async {
        await tx
            .get(chatControllerProvider.notifier)
            .sendImage(matchId: widget.matchId, senderId: uid);
      });
    } catch (_) {
      return;
    }
  }

  ChatThreadActionUi _threadActionUi() {
    return ChatThreadActionUi(
      showNothingToShare: () {
        if (!mounted) return;
        showCatchNotice(context, context.l10n.chatShareNothing);
      },
      showReported: (name) {
        if (!mounted) return;
        showCatchNotice(context, context.l10n.chatReported(name: name));
      },
      showShareCard: (request) {
        if (!mounted) return;
        unawaited(
          showChatShareCardSheet(
            context,
            messages: request.messages,
            currentUid: request.currentUid,
            event: request.event,
            share: request.share,
          ),
        );
      },
      confirmBlock: (targetName) async {
        if (!mounted) return false;
        return await showBlockUserDialog(context: context, name: targetName) ==
            true;
      },
      closeAfterBlock: () {
        if (mounted) CatchWorkspaceBackScope.goBack(context);
      },
    );
  }

  void _openOtherProfile(HostChatScreenState chatState) {
    final request = _threadActionController.profileNavigationRequest(chatState);
    if (request == null) return;

    context.pushNamed(
      Routes.publicProfileScreen.name,
      pathParameters: {'uid': request.uid},
      extra: request.profile,
    );
  }

  CatchActionMenuItem<ChatThreadAction> _threadActionMenuItem(
    BuildContext context,
    ChatThreadAction action,
  ) {
    return switch (action) {
      ChatThreadAction.shareCard => CatchActionMenuItem(
        value: ChatThreadAction.shareCard,
        label: context.l10n.chatsChatScreenLabelShareCard,
        icon: CatchIcons.platformShare(),
      ),
      ChatThreadAction.report => CatchActionMenuItem(
        value: ChatThreadAction.report,
        label: context.l10n.chatsChatScreenLabelReport,
        icon: CatchIcons.flag,
      ),
      ChatThreadAction.block => CatchActionMenuItem(
        value: ChatThreadAction.block,
        label: context.l10n.chatsChatScreenLabelBlock,
        icon: CatchIcons.block,
        isDestructive: true,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(uidProvider, (_, next) {
      if (next.value != null) {
        _resetUnread(next.value);
      }
    });

    ref.listen(watchConversationMessagesProvider(widget.matchId), (
      previous,
      next,
    ) {
      next.whenData((messages) {
        _readMarkerController.markForIncomingLatest(
          uid: ref.read(uidProvider).value,
          messages: messages,
        );
      });
    });

    final routeState = ref.watch(
      chatRouteStateProvider(
        ChatRouteStateArgs(
          matchId: widget.matchId,
          initialProfile: widget.otherProfile,
        ),
      ),
    );
    final chatState = routeState.chatState;
    final availableThreadActions = chatState.threadActions
        .where((action) => !chatState.disabledThreadActions.contains(action))
        .toList(growable: false);
    final conversationContext = chatConversationContextFor(
      isHostInquiry: routeState.lookupState.isHostInquiry,
      viewerIsHost: AppConfig.appRole.isHost,
      isCrossPathsEventPlan:
          routeState.matchAsync.value?.isCrossPathsEventPlan == true,
    );
    final routeError = routeState.routeError;
    final authError = routeState.authError;
    final gone =
        (routeState.matchAsync.isSettledData &&
            routeState.matchAsync.value == null) ||
        // The rules refuse a chat that was blocked or removed.
        switch (routeState.matchAsync.error) {
          final error? => isPermissionDenied(error),
          null => false,
        };

    // What failed stands over the composer, where messages are sent from; a
    // block is pressed in the menu, which has closed by then.
    final failure =
        [
              (
                ChatController.sendMessageMutation(widget.matchId),
                context.l10n.chatMessageNotSent,
              ),
              (
                ChatController.sendImageMutation(widget.matchId),
                context.l10n.chatPhotoNotSent,
              ),
              (
                ChatController.blockUserMutation(widget.matchId),
                context.l10n.chatNotBlocked(name: chatState.name),
              ),
            ]
            .map((each) => (failedMutationError(ref.watch(each.$1)), each.$2))
            .where((each) => each.$1 != null)
            .firstOrNull;
    final controls = failedMutationError(
      ref.watch(SuvbotController.requestMutation),
    );
    final l10n = context.l10n;
    final menu = availableThreadActions.isEmpty
        ? null
        : CatchActionMenu<ChatThreadAction>(
            tooltip: l10n.chatsChatScreenTooltipChatActions,
            onSelected: (action) {
              _forgetFailure();
              unawaited(
                _threadActionController.runThreadAction(
                  action: action,
                  chatState: chatState,
                  messages: routeState.messages,
                  uid: routeState.uid,
                  event: routeState.event,
                  share: routeState.share,
                  ui: _threadActionUi(),
                ),
              );
            },
            items: availableThreadActions
                .map((action) => _threadActionMenuItem(context, action))
                .toList(),
          );
    final profileAction = chatState.profileNavigationEnabled
        ? CatchIconAction.toolbar(
            key: const ValueKey<String>('chat-profile'),
            tooltip: l10n.chatsProfileAction,
            icon: CatchIcons.person,
            onPressed: () => _openOtherProfile(chatState),
          )
        : null;
    final kicker = routeState.event?.title;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embedded)
          CatchPageBody(
            child: CatchPaneHeader(
              key: const ValueKey<String>('chat-pane-header'),
              title: chatState.name,
              kicker: kicker,
              actions: [?profileAction, ?menu],
            ),
          ),
        Expanded(
          child: authError != null
              ? ChatThreadStateBody(
                  catchDataFailed(
                    context,
                    authError,
                    failed: l10n.chatsChatScreenTitleMessagesUnavailable,
                    errorContext: AppErrorContext.auth,
                    onRetry: () => ref.invalidate(uidProvider),
                  ),
                )
              : gone
              ? ChatThreadStateBody(
                  CatchData.empty(
                    CatchEmptyState(
                      icon: CatchIcons.noResults,
                      title: l10n.chatGone,
                      actions: [
                        if (!widget.embedded)
                          CatchButton(
                            label: l10n.sharedActionGoBack,
                            onPressed: () =>
                                CatchWorkspaceBackScope.goBack(context),
                          ),
                      ],
                    ),
                  ),
                )
              : routeError == null
              ? CatchAsyncBoundary<List<ChatMessage>>(
                  value: _asyncValue(routeState.displayMessagesAsync),
                  onRetry: chatState.messagesRetryIntent == null
                      ? null
                      : () => _retryController.retry(
                          chatState.messagesRetryIntent!,
                        ),
                  loadingBuilder: (_) => const ChatLoadingBody(),
                  errorBuilder: (context, error, _, onRetry) =>
                      ChatThreadStateBody(
                        catchDataFailed(
                          context,
                          error,
                          failed: l10n.chatsChatScreenTitleMessagesUnavailable,
                          errorContext: AppErrorContext.chat,
                          onRetry: onRetry,
                        ),
                      ),
                  builder: (context, messages) => ChatMessageList(
                    messages: messages,
                    currentUid: routeState.uid,
                    event: routeState.event,
                    otherName: chatState.messageOtherName,
                    otherPhotoUrl: chatState.photoUrl,
                    conversationContext: conversationContext,
                    showEventContext: routeState.showEventContextHeader,
                    scrollController: _scroll,
                  ),
                )
              : ChatThreadStateBody(
                  catchDataFailed(
                    context,
                    routeError.error,
                    failed: l10n.chatsChatScreenTitleMessagesUnavailable,
                    errorContext: AppErrorContext.chat,
                    onRetry: () =>
                        _retryController.retry(routeError.retryIntent),
                  ),
                ),
        ),
        if (routeState.showSuvbotActionBar)
          SuvbotDock(
            actions: routeState.suvbotActionsAsync,
            error: controls,
            pending: routeState.suvbotPending,
            onAction: _runSuvbotAction,
            onTextAction: _runSuvbotTextAction,
            onRetry: () => _retryController.retry(
              chatState.suvbotActionsRetryIntent ??
                  HostChatRetryIntent.reloadSuvbotActions,
            ),
          ),
        if (failure case (final error?, final title))
          CatchPageBody(
            padding: CatchInsets.pageHorizontal.copyWith(
              bottom: CatchSpacing.s2,
            ),
            child: CatchLocalizedErrorBanner(
              error,
              title: title,
              context: AppErrorContext.chat,
            ),
          ),
        if (routeState.showComposer && !gone)
          ChatInput(
            controller: _textController,
            sending: routeState.sendMessagePending,
            onSend: chatState.composerBlock == null ? _send : null,
            onSendImage: chatState.composerBlock == null ? _sendImage : null,
            disabledReason: switch (chatState.composerBlock) {
              null => null,
              HostChatComposerBlock.loading => context.l10n.chatComposerLoading,
              HostChatComposerBlock.unavailable =>
                context.l10n.chatComposerUnavailable,
              HostChatComposerBlock.closed => context.l10n.chatComposerClosed,
            },
            sendingImage: routeState.sendImagePending,
          ),
      ],
    );
    // Beside the inbox the pane header stands in for the top bar.
    if (widget.embedded) {
      return CatchScreen.fixed(
        key: const ValueKey<String>('chat-pane'),
        body: body,
      );
    }

    return CatchRoot(
      child: CatchScreen.thread(
        key: const ValueKey<String>('chat-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: chatState.name,
          status: kicker,
          // The name opens the person, so the bar needs no icon for it.
          identity: chatState.nameKnown
              ? CatchTopBarIdentity(
                  name: chatState.name,
                  imageUrl: chatState.photoUrl,
                  label: l10n.chatsProfileAction,
                  onPressed: chatState.profileNavigationEnabled
                      ? () => _openOtherProfile(chatState)
                      : null,
                )
              : null,
          back: const CatchTopBarBack(),
          actions: [?menu],
        ),
        body: body,
      ),
    );
  }
}

AsyncValue<T> _asyncValue<T>(CatchAsyncState<T> state) {
  return switch (state.status) {
    CatchAsyncStatus.data => AsyncData(state.value as T),
    CatchAsyncStatus.loading => const AsyncLoading(),
    CatchAsyncStatus.error => AsyncError(state.error!, StackTrace.empty),
  };
}
