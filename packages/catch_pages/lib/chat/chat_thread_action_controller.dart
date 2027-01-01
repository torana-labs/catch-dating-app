import 'package:catch_events/domain/event.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/chat_controller.dart';
import 'package:catch_pages/chat/host_chat_screen_state.dart';
import 'package:catch_pages/chat/widgets/chat_share_card.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatThreadActionController {
  const ChatThreadActionController({required this.safetyRunner});

  final ChatSafetyActionRunner safetyRunner;

  ChatProfileNavigationRequest? profileNavigationRequest(
    HostChatScreenState chatState,
  ) {
    final otherUid = chatState.otherUid;
    if (otherUid == null || !chatState.profileNavigationEnabled) {
      return null;
    }

    return ChatProfileNavigationRequest(
      uid: otherUid,
      profile: chatState.profile,
    );
  }

  Future<void> runThreadAction({
    required ChatThreadAction action,
    required HostChatScreenState chatState,
    required List<ChatMessage> messages,
    required String? uid,
    required Event? event,
    required ExternalShareController share,
    required ChatThreadActionUi ui,
  }) async {
    final intent = chatState.intentForThreadAction(action);
    if (intent == null) return;

    await runIntent(
      intent,
      messages: messages,
      uid: uid,
      event: event,
      share: share,
      ui: ui,
    );
  }

  Future<void> runIntent(
    HostChatActionIntent intent, {
    required List<ChatMessage> messages,
    required String? uid,
    required Event? event,
    required ExternalShareController share,
    required ChatThreadActionUi ui,
  }) async {
    switch (intent.type) {
      case HostChatActionIntentType.shareCard:
        if (uid == null) return;
        if (!hasShareableChatMessages(messages)) {
          ui.showNothingToShare();
          return;
        }

        ui.showShareCard(
          ChatShareCardRequest(
            messages: messages,
            currentUid: uid,
            event: event,
            share: share,
          ),
        );
        return;
      case HostChatActionIntentType.reportUser:
        final targetUserId = intent.targetUserId;
        final targetName = intent.targetName;
        if (targetUserId == null || targetName == null) return;

        if (!await safetyRunner.reportUser(
          targetUserId: targetUserId,
          targetName: targetName,
        )) {
          return;
        }
        ui.showReported(targetName);
        return;
      case HostChatActionIntentType.blockUser:
        final targetUserId = intent.targetUserId;
        final targetName = intent.targetName;
        if (targetUserId == null || targetName == null) return;

        final confirmed = await ui.confirmBlock(targetName);
        if (!confirmed) return;

        if (!await safetyRunner.blockUser(targetUserId: targetUserId)) return;
        ui.closeAfterBlock();
        return;
    }
  }
}

class ChatProfileNavigationRequest {
  const ChatProfileNavigationRequest({
    required this.uid,
    required this.profile,
  });

  final String uid;
  final PublicProfile? profile;
}

class ChatShareCardRequest {
  const ChatShareCardRequest({
    required this.messages,
    required this.currentUid,
    required this.event,
    required this.share,
  });

  final List<ChatMessage> messages;
  final String currentUid;
  final Event? event;
  final ExternalShareController share;
}

class ChatThreadActionUi {
  const ChatThreadActionUi({
    required this.showNothingToShare,
    required this.showReported,
    required this.showShareCard,
    required this.confirmBlock,
    required this.closeAfterBlock,
  });

  final void Function() showNothingToShare;
  final void Function(String targetName) showReported;
  final void Function(ChatShareCardRequest request) showShareCard;
  final Future<bool> Function(String targetName) confirmBlock;
  final void Function() closeAfterBlock;
}

/// Runs a safety action and says whether it went through. A failure is already
/// on screen: the report sheet keeps its own, and the chat listens to the block.
abstract class ChatSafetyActionRunner {
  /// Asks why first; false too when the sheet is closed without a report.
  Future<bool> reportUser({
    required String targetUserId,
    required String targetName,
  });

  Future<bool> blockUser({required String targetUserId});
}

class RiverpodChatSafetyActionRunner implements ChatSafetyActionRunner {
  const RiverpodChatSafetyActionRunner({
    required this.ref,
    required this.matchId,
  });

  final WidgetRef ref;
  final String matchId;

  @override
  Future<bool> reportUser({
    required String targetUserId,
    required String targetName,
  }) => showPersonReportSheet(
    ref.context,
    name: targetName,
    onSend: (reason) => ref
        .read(chatControllerProvider.notifier)
        .reportUser(
          targetUserId: targetUserId,
          matchId: matchId,
          reason: reason,
        ),
  );

  @override
  Future<bool> blockUser({required String targetUserId}) => _run(
    ChatController.blockUserMutation(matchId),
    (chat) => chat.blockUser(targetUserId: targetUserId),
  );

  Future<bool> _run(
    Mutation<void> mutation,
    Future<void> Function(ChatController chat) action,
  ) async {
    try {
      await mutation.run(
        ref,
        (tx) => action(tx.get(chatControllerProvider.notifier)),
      );
      return true;
    } on Object catch (_) {
      // The chat shows the mutation's own error.
      return false;
    }
  }
}
