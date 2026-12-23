import 'package:catch_platform/app_config.dart';

enum ForegroundNotificationKind {
  match,
  message,
  eventChatMessage,
  agentNotice,
}

/// A validated arrival event, not a durable Activity row or a navigation URL
/// supplied by the network. Its destination is derived locally from the role.
class ForegroundNotification {
  const ForegroundNotification({
    required this.id,
    required this.uid,
    required this.matchId,
    required this.eventId,
    required this.kind,
    required this.role,
    this.organizerId,
    this.title,
    this.body,
    this.actorName,
    this.actorAvatarUrl,
  });

  final String id;
  final String uid;
  final String? matchId, eventId;
  final ForegroundNotificationKind kind;
  final AppRole role;

  /// Set for an [ForegroundNotificationKind.agentNotice]: the organizer the
  /// agent works for.
  final String? organizerId;
  final String? title;
  final String? body;
  final String? actorName;
  final String? actorAvatarUrl;

  String get route => switch (kind) {
    ForegroundNotificationKind.eventChatMessage =>
      '/events/${Uri.encodeComponent(eventId!)}/chat',
    ForegroundNotificationKind.agentNotice => Uri(
      path: '/host/organizer',
      queryParameters: {'organizerId': organizerId!, 'tab': 'agents'},
    ).toString(),
    _ when role.isHost => '/host/inbox/${Uri.encodeComponent(matchId!)}',
    _ => '/chats/${Uri.encodeComponent(matchId!)}',
  };
  String get dedupeKey => 'arrival.$route';

  static ForegroundNotification? parse({
    required Map<String, Object?> data,
    required String uid,
    required AppRole role,
    String? deliveryId,
    String? title,
    String? body,
  }) {
    final kind = switch (data['type']) {
      'match' => ForegroundNotificationKind.match,
      'message' => ForegroundNotificationKind.message,
      'eventChatMessage' => ForegroundNotificationKind.eventChatMessage,
      'agentApprovalAsked' ||
      'agentUnusualReading' => ForegroundNotificationKind.agentNotice,
      _ => null,
    };
    final matchId = _safeDocumentId(data['matchId']);
    final roomEventId = _safeDocumentId(data['eventId']);
    final organizerId = _safeDocumentId(data['organizerId']);
    final recipient = data['recipientUid'];
    final targetRole = data['appRole'];
    if (uid.isEmpty ||
        kind == null ||
        switch (kind) {
          ForegroundNotificationKind.eventChatMessage => roomEventId == null,
          ForegroundNotificationKind.agentNotice =>
            organizerId == null || !role.isHost,
          _ => matchId == null,
        } ||
        (recipient != null && recipient != uid) ||
        (targetRole != null && targetRole != role.value) ||
        (role.isHost && kind == ForegroundNotificationKind.match)) {
      return null;
    }
    final deliveryIdentity =
        _text(data['notificationId']) ??
        _text(deliveryId) ??
        _text(data['messageId']);
    // Message bodies are not event identities. Without an id, fail closed
    // rather than replaying/replacing unrelated messages with identical copy.
    if (deliveryIdentity == null && kind != ForegroundNotificationKind.match) {
      return null;
    }
    final avatar = _text(data['actorAvatarUrl']);
    final avatarUri = avatar == null ? null : Uri.tryParse(avatar);
    return ForegroundNotification(
      id: 'arrival.${deliveryIdentity ?? 'match_$matchId'}',
      uid: uid,
      matchId: matchId,
      eventId: roomEventId,
      kind: kind,
      role: role,
      organizerId: organizerId,
      title: _text(title),
      body: _text(body),
      actorName: _text(data['actorName']),
      actorAvatarUrl: avatarUri?.scheme == 'https' && avatarUri!.host.isNotEmpty
          ? avatar
          : null,
    );
  }

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static String? _safeDocumentId(Object? value) {
    if (value is! String ||
        value.isEmpty ||
        value.length > 180 ||
        value.trim() != value ||
        value == '.' ||
        value == '..' ||
        value.contains('/') ||
        value.contains('\\')) {
      return null;
    }
    return value;
  }
}
