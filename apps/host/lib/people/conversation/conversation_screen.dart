import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/people/conversation/conversation_body.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_history_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/chat/chat_controller.dart';
import 'package:catch_pages/chat/widgets/chat_share_card.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/drafts/form_draft_controller.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_safety/parts/block_user_dialog.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Catch actions a host can take on a person's Catch conversation.
enum HostConversationAction { share, report, block }

/// One person's conversation with the organizer, Catch and WhatsApp
/// together. A reply goes where the person last wrote.
///
/// It watches [hostConversationControllerProvider], keeps the drafts in
/// the [drafts] Messages owns (by person and scope, for the
/// signed-in account),
/// marks each Catch conversation read while its newest message is in view,
/// and sends with the shared chat controller (Catch text and photos) or
/// [HostConversationCommands.reply] (WhatsApp inside its 24-hour window).
/// Share card, Report and Block act on the person's Catch conversation.
class HostConversationScreen extends ConsumerStatefulWidget {
  const HostConversationScreen({
    super.key,
    required this.request,
    required this.drafts,
    required this.onBack,
    this.presentation = HostConversationPresentation.screen,
  });

  final HostConversationRequest request;

  /// The reply drafts, owned by Messages so a draft survives moving between
  /// conversations; cleared with the account.
  final HostReplyDrafts drafts;
  final VoidCallback onBack;
  final HostConversationPresentation presentation;

  @override
  ConsumerState<HostConversationScreen> createState() =>
      _HostConversationScreenState();
}

class _HostConversationScreenState extends ConsumerState<HostConversationScreen>
    with FormDraftKeeping {
  final _composer = TextEditingController();
  final _scroll = CatchMessageListController();
  bool _sendingPhoto = false;
  bool _acting = false;

  /// Why the last photo or block did not go through.
  Object? _failure;
  bool _atLatest = true;
  final Map<String, String> _markedLatest = {};
  final Set<String> _readFailures = {};
  Timer? _windowTimer;
  DateTime? _windowClose;
  HostReplyDrafts? _drafts;

  /// Drafts are kept per person and scope, so one never depends on where the
  /// reply will go.
  String _draftKey(HostConversationState state) =>
      '${state.person?.key}/${state.scope?.eventId ?? state.scope?.programId ?? 'general'}';

  @override
  void initState() {
    super.initState();
    _composer.addListener(_saveDraft);
    _scroll.atNewest.addListener(_trackLatest);
  }

  @override
  void didUpdateWidget(covariant HostConversationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request != widget.request) {
      _saveDraft();
      leaveDraft();
      // The next build reattaches the drafts for the new conversation.
      _openKey = null;
      _drafts?.removeListener(_syncDraft);
      _drafts = null;
      _markedLatest.clear();
      _readFailures.clear();
      _failure = null;
      _composer.text = '';
    }
  }

  @override
  void dispose() {
    _saveDraft();
    _drafts?.removeListener(_syncDraft);
    _windowTimer?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The draft key of the conversation last built, kept so the
  /// listeners and dispose never read providers.
  String? _openKey;

  void _trackLatest() {
    final atLatest = _scroll.atNewest.value;
    if (atLatest != _atLatest && mounted) setState(() => _atLatest = atLatest);
  }

  void _saveDraft() {
    final key = _openKey;
    if (key == null || _drafts == null) return;
    _drafts?.setText(key, _composer.text);
    keepDraft();
  }

  /// Messages owns the draft while the app runs; this phone's copy brings it
  /// back after the app closed. The composer clears as a reply goes out, so
  /// one on its way is never kept.
  @override
  Map<String, Object?>? get draftValues =>
      _composer.text.trim().isEmpty ? null : {'text': _composer.text};

  @override
  void restoreDraft(Map<String, Object?> values) {
    final key = _openKey;
    if (key == null || (_drafts?.sending(key) ?? true)) return;
    if (values['text'] case final String text) _composer.text = text;
  }

  void _syncDraft() {
    final drafts = _drafts;
    if (!mounted || drafts == null) return;
    final key = _openKey;
    final text = key == null ? '' : drafts.text(key);
    if (_composer.text != text) _composer.text = text;
    setState(() {});
  }

  void _attachDrafts(HostReplyDrafts drafts, HostConversationState state) {
    if (identical(drafts, _drafts)) return;
    _drafts?.removeListener(_syncDraft);
    _drafts = drafts..addListener(_syncDraft);
    _composer.text = drafts.text(_draftKey(state));
  }

  bool _sending(HostConversationState state) =>
      _drafts?.sending(_draftKey(state)) ?? false;

  HostConversationRoute? _replyRoute(HostConversationState state) {
    final inUse = state.route(_drafts?.routeInUse(_draftKey(state)));
    return inUse != null && inUse.available ? inUse : state.replyRoute;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostConversationControllerProvider(widget.request));
    final drafts = widget.drafts;
    if (state.status == HostConversationStatus.ready) {
      _openKey = _draftKey(state);
      watchDraft('reply/$_openKey');
      _attachDrafts(drafts, state);
      _markVisibleRead(state);
      _scheduleWindowClose(state.nextWindowClose);
    }
    // Share card, Report and Block, for a person with a verified Catch
    // conversation.
    final conversationId = state.actionConversationId;
    final personUid = state.person?.linkedUid;
    final actions = conversationId == null || personUid == null
        ? null
        : CatchActionMenu<HostConversationAction>(
            key: ValueKey<String>('${state.person?.key}/actions'),
            tooltip: l10n.chatsChatScreenTooltipChatActions,
            enabled: !_acting,
            onSelected: (action) =>
                unawaited(_act(state, action, conversationId, personUid)),
            items: [
              if (hasShareableChatMessages(state.actionMessages))
                CatchActionMenuItem(
                  value: HostConversationAction.share,
                  label: l10n.chatsChatScreenLabelShareCard,
                  icon: CatchIcons.platformShare(
                    platform: defaultTargetPlatform,
                  ),
                ),
              CatchActionMenuItem(
                value: HostConversationAction.report,
                label: l10n.chatsChatScreenLabelReport,
                icon: CatchIcons.flag,
              ),
              CatchActionMenuItem(
                value: HostConversationAction.block,
                label: l10n.chatsChatScreenLabelBlock,
                icon: CatchIcons.block,
                isDestructive: true,
              ),
            ],
          );
    final body = HostConversationBody(
      state: state,
      composer: _composer,
      scroll: _scroll,
      presentation: widget.presentation,
      replyRoute: _replyRoute(state),
      sending: _sending(state),
      sendingPhoto: _sendingPhoto,
      failures: [?_drafts?.failure(_draftKey(state)), ?_failure],
      onBack: widget.onBack,
      onSend: (text) => unawaited(_send(state, text)),
      onSendPhoto: () => unawaited(_sendPhoto(state)),
      onLoadOlder: () {
        for (final older in state.older) {
          if (older.loading) continue;
          unawaited(
            ref
                .read(
                  hostConversationHistoryProvider(
                    older.conversationId,
                  ).notifier,
                )
                .loadMore(),
          );
        }
      },
      onRetry: () {
        setState(_readFailures.clear);
        ref
            .read(hostConversationReadActionsProvider)
            .retryHostConversationReads(widget.request, state);
      },
      menu: actions,
    );
    if (widget.presentation == HostConversationPresentation.pane) return body;
    final person = state.person;
    return CatchScreen.thread(
      key: const ValueKey<String>('host-conversation-screen'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        back: CatchTopBarBack(
          label: l10n.hostPeopleBack,
          onPressed: widget.onBack,
        ),
        title: hostConversationTitle(l10n, state),
        status: person == null ? null : hostConversationKicker(l10n, state),
        identity: person == null
            ? null
            : CatchTopBarIdentity(
                name: person.displayName,
                imageUrl: person.photoUrl,
              ),
        actions: [?actions],
      ),
      body: body,
    );
  }

  /// Marks each Catch conversation read once its newest message is in view,
  /// once per message. A failed mark is logged and not retried until the
  /// host asks to try again.
  void _markVisibleRead(HostConversationState state) {
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value;
    if (!_atLatest || uid == null) return;
    for (final entry in state.latestByConversation.entries) {
      final conversationId = entry.key;
      if (_readFailures.contains(conversationId) ||
          _markedLatest[conversationId] == entry.value) {
        continue;
      }
      _markedLatest[conversationId] = entry.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_atLatest ||
            catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value != uid) {
          return;
        }
        final logger = ref.read(errorLoggerProvider);
        unawaited(
          ref
              .read(hostConversationCommandsProvider)
              .markRead(conversationId, uid)
              .catchError((Object error, StackTrace stackTrace) {
                logger.logError(
                  error,
                  stackTrace,
                  reason: 'Could not mark the visible conversation read',
                );
                if (mounted) {
                  setState(() {
                    _readFailures.add(conversationId);
                    _markedLatest.remove(conversationId);
                  });
                }
              }),
        );
      });
    }
  }

  /// Reads the conversation again when the soonest WhatsApp window closes,
  /// so its route stops taking replies.
  void _scheduleWindowClose(DateTime? close) {
    if (close == _windowClose) return;
    _windowTimer?.cancel();
    _windowClose = close;
    if (close == null) return;
    final now = ref.read(appClockProvider).now();
    _windowTimer = Timer(close.difference(now), () {
      if (!mounted) return;
      _windowClose = null;
      ref.invalidate(hostConversationControllerProvider(widget.request));
    });
  }

  Future<void> _send(HostConversationState state, String text) async {
    final route = _replyRoute(state);
    final drafts = _drafts;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value;
    final person = state.person;
    final body = text.trim();
    if (route == null ||
        drafts == null ||
        uid == null ||
        person == null ||
        body.isEmpty) {
      return;
    }
    final key = _draftKey(state);
    final operation = drafts.begin(key, body, route: route.key);
    if (operation == null) return;
    // The phone's copy and the app outlive this screen.
    final root = Navigator.of(context, rootNavigator: true);
    final kept = ref.read(formDraftControllerProvider('reply/$key').notifier);
    Object? failure;
    try {
      switch (route.channel) {
        case HostConversationChannel.catchApp:
          await ref
              .read(chatControllerProvider.notifier)
              .sendMessage(
                matchId: route.sourceId,
                senderId: uid,
                text: body,
                messageId: operation,
              );
        case HostConversationChannel.whatsapp:
          final thread = state.whatsappThreads[route.key];
          if (thread == null) {
            throw StateError('The WhatsApp thread is unavailable.');
          }
          await ref
              .read(hostConversationCommandsProvider)
              .reply(
                organizerId: person.organizerId,
                thread: thread,
                body: body,
                idempotencyKey: operation,
              );
      }
    } on Object catch (error) {
      failure = error;
      if (!mounted) {
        kept.keep({'text': body});
        sayHostPeopleFailure(root, error, AppErrorContext.chat);
      }
    } finally {
      drafts.finish(key, operation, failure: failure);
    }
  }

  Future<void> _sendPhoto(HostConversationState state) async {
    final route = state.photoRoute;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value;
    if (_sendingPhoto || route == null || uid == null) return;
    final root = Navigator.of(context, rootNavigator: true);
    setState(() {
      _sendingPhoto = true;
      _failure = null;
    });
    try {
      // provider-graph: ownership-widget-async:_HostConversationScreenState._sendPhoto:await:chatControllerProvider.sendImage watch CAT156 -- Carried from the inbox person conversation: the photo picker and upload run in the shared chat controller; this method only holds the local sending flag and why it failed.
      await ref
          .read(chatControllerProvider.notifier)
          .sendImage(matchId: route.sourceId, senderId: uid);
    } on Object catch (error) {
      if (!mounted) {
        return sayHostPeopleFailure(root, error, AppErrorContext.chat);
      }
      setState(() => _failure = writeFailure(error));
    } finally {
      if (mounted) setState(() => _sendingPhoto = false);
    }
  }

  Future<void> _act(
    HostConversationState state,
    HostConversationAction action,
    String conversationId,
    String personUid,
  ) async {
    if (_acting) return;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value;
    final name = state.person?.displayName ?? '';
    if (uid == null) return;
    if (action == HostConversationAction.share) {
      await showChatShareCardSheet(
        context,
        messages: state.actionMessages,
        currentUid: uid,
        event: null,
        share: ref.read(externalShareControllerProvider),
      );
      return;
    }
    if (action == HostConversationAction.report) {
      // The sheet asks why, sends it and keeps its own failure.
      // provider-graph: ownership-widget-async:_HostConversationScreenState._act:await:chatControllerProvider.reportUser watch CAT156 -- The shared chat controller owns the report and the sheet its busy state; this method only hands the picked reason over and confirms it was sent.
      final sent = await showPersonReportSheet(
        context,
        name: name,
        onSend: (reason) => ref
            .read(chatControllerProvider.notifier)
            .reportUser(
              targetUserId: personUid,
              matchId: conversationId,
              reason: reason,
            ),
      );
      if (sent && mounted) {
        showCatchNotice(
          context,
          context
              .l10n
              .publicProfilePublicProfileScreenVisiblecopyReportSubmitted,
        );
      }
      return;
    }
    final root = Navigator.of(context, rootNavigator: true);
    setState(() => _acting = true);
    try {
      if (await showBlockUserDialog(context: context, name: name) != true ||
          !mounted) {
        return;
      }
      setState(() => _failure = null);
      // provider-graph: ownership-widget-async:_HostConversationScreenState._act:await:chatControllerProvider.blockUser watch CAT156 -- Carried from the inbox person menu: the shared chat controller owns the block; this method only holds the local busy flag and leaves the conversation once it succeeds.
      await ref
          .read(chatControllerProvider.notifier)
          .blockUser(targetUserId: personUid);
      if (mounted) widget.onBack();
    } on Object catch (error) {
      if (!mounted) {
        return sayHostPeopleFailure(root, error, AppErrorContext.chat);
      }
      setState(() => _failure = writeFailure(error));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }
}
