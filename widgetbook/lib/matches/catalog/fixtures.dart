import 'package:catch_connections/domain/match.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/widgets/chat_share_card.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_pages/inbox/match_celebration_dialog.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_test_support/design_fixtures/matches_chat_surface_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

final widgetbookMatchesConsumerMatches =
    MatchesChatSurfaceFixtures.populatedMatches;

final widgetbookMatchesHostMatches =
    MatchesChatSurfaceFixtures.hostInquiryMatches;

final widgetbookMatchesTaylorMatch =
    MatchesChatSurfaceFixtures.activeConversationMatch();

final widgetbookMatchesEvent = MatchesChatSurfaceFixtures.event;

final widgetbookMatchesOrganizer = MatchesChatSurfaceFixtures.organizer;

class WidgetbookMatchesCelebrationPreview extends StatelessWidget {
  const WidgetbookMatchesCelebrationPreview({super.key, required this.match});

  final Match match;

  @override
  Widget build(BuildContext context) {
    return MatchCelebrationDialog(
      match: match,
      otherUid: match.otherId(MatchesChatSurfaceFixtures.viewerUid),
      onSendMessage: () {},
      onKeepSwiping: () {},
    );
  }
}

class WidgetbookMatchesShareCardPreview extends StatelessWidget {
  const WidgetbookMatchesShareCardPreview({
    super.key,
    required this.messages,
    required this.event,
  });

  final List<ChatMessage> messages;
  final Event event;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: CatchExternalShareSheet(
            media: ChatShareCard(
              messages: messages,
              currentUid: MatchesChatSurfaceFixtures.viewerUid,
              event: event,
            ),
            share: ExternalShareController((_) async {}),
            fileName: 'catch-chat-card.png',
            buttonLabel: 'Share card',
            footnote: 'Names, photos, and timestamps are hidden.',
            subject: 'Catch chat card',
            text: 'Shared from Catch.',
            maxWidth: CatchLayout.chatShareCardWidth,
            pixelRatio: CatchLayout.chatShareCardPixelRatio,
          ),
        ),
      ),
    );
  }
}

ChatsListViewModel widgetbookMatchesConsumerViewModel() {
  return widgetbookMatchesViewModelFor(
    uid: MatchesChatSurfaceFixtures.viewerUid,
    matches: widgetbookMatchesConsumerMatches,
  );
}

ChatsListViewModel widgetbookMatchesEmptySearchViewModel({
  required int totalThreadCount,
}) {
  return ChatsListViewModel(
    newMatches: const [],
    conversations: const [],
    totalThreadCount: totalThreadCount,
  );
}

ChatsListViewModel widgetbookMatchesViewModelFor({
  required String uid,
  required List<Match> matches,
}) {
  final newMatches = <ChatThreadPreview>[];
  final conversations = <ChatThreadPreview>[];
  for (final match in matches) {
    final preview = widgetbookMatchesThreadPreviewFor(match: match, uid: uid);
    if (preview.hasConversation) {
      conversations.add(preview);
    } else {
      newMatches.add(preview);
    }
  }
  newMatches.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  conversations.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return ChatsListViewModel(
    newMatches: List.unmodifiable(newMatches),
    conversations: List.unmodifiable(conversations),
    totalThreadCount: matches.length,
  );
}

ChatThreadPreview widgetbookMatchesThreadPreviewFor({
  required Match match,
  required String uid,
}) {
  final otherUid = match.otherId(uid);
  final profile = MatchesChatSurfaceFixtures.profileFor(otherUid);
  final hostProfile = match.isOrganizerHostInquiry
      ? widgetbookMatchesOrganizer.displayHostProfiles
            .where((host) => host.uid == otherUid)
            .firstOrNull
      : null;
  final displayName = hostProfile?.displayName ?? profile.name;
  final hasConversation = match.lastMessagePreview != null;
  final previewText = !hasConversation
      ? match.isOrganizerHostInquiry
            ? 'Ask the host'
            : 'You picked each other'
      : match.lastMessageSenderId == uid
      ? 'You: ${match.lastMessagePreview}'
      : match.lastMessagePreview!;

  return ChatThreadPreview(
    match: match,
    matchId: match.id,
    otherUid: otherUid,
    displayName: displayName,
    photoUrl: hostProfile?.avatarUrl ?? profile.primaryPhotoThumbnailUrl,
    previewText: previewText,
    timestamp: match.lastMessageAt ?? match.createdAt,
    unreadCount: match.unreadConversationCountFor(uid),
    hasConversation: hasConversation,
    eventIds: match.eventIds,
  );
}
