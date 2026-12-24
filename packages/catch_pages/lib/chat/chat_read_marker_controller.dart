import 'dart:async';

import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/chat_read_marker_state.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:flutter_riverpod/misc.dart';

typedef ChatReadMarkerProviderReader =
    T Function<T>(ProviderListenable<T> provider);

class ChatReadMarkerController {
  ChatReadMarkerController({
    required this.conversationId,
    required this.repository,
    required this.errorLogger,
    ChatReadMarkerState? state,
  }) : _state = state ?? ChatReadMarkerState();

  factory ChatReadMarkerController.fromReader({
    required String conversationId,
    required ChatReadMarkerProviderReader read,
    ChatReadMarkerState? state,
  }) {
    return ChatReadMarkerController(
      conversationId: conversationId,
      repository: read(conversationRepositoryProvider),
      errorLogger: read(errorLoggerProvider),
      state: state,
    );
  }

  final String conversationId;
  final ConversationRepository repository;
  final ErrorLogger errorLogger;
  final ChatReadMarkerState _state;

  bool markForUid(String? uid, {bool force = false}) {
    final uidToMark = _state.markForUid(uid, force: force);
    if (uidToMark == null) return false;
    _markRead(uidToMark);
    return true;
  }

  bool markForIncomingLatest({
    required String? uid,
    required List<ChatMessage> messages,
  }) {
    final uidToMark = _state.markForIncomingLatest(
      uid: uid,
      messages: messages,
    );
    if (uidToMark == null) return false;
    _markRead(uidToMark);
    return true;
  }

  bool markOnDispose() {
    final uidToMark = _state.disposeMarkUid;
    if (uidToMark == null) return false;
    _markRead(uidToMark);
    return true;
  }

  /// Nobody waits for this, so a failure is logged and the count stays.
  void _markRead(String uid) {
    unawaited(
      repository
          .markRead(conversationId: conversationId, uid: uid)
          .catchError(
            (Object error, StackTrace stackTrace) => errorLogger.logError(
              error,
              stackTrace,
              reason: 'Marking a chat as read failed',
            ),
          ),
    );
  }
}
