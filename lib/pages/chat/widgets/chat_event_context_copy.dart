import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/pages/chat/chat_conversation_context.dart';
import 'package:catch_kernel/activity_taxonomy.dart';

const chatContextFallbackStamp = 'You met at an event';

String chatContextStampFor(
  Event? event, {
  ChatConversationContext conversationContext = ChatConversationContext.match,
}) {
  if (conversationContext != ChatConversationContext.match) {
    return conversationContext == ChatConversationContext.crossPathsEventPlan
        ? 'Event plan'
        : 'Event question';
  }
  if (event == null) return chatContextFallbackStamp;
  return chatContextStampForActivity(event.activityKind);
}

String chatContextStampForActivity(ActivityKind kind) {
  return switch (kind) {
    ActivityKind.socialRun || ActivityKind.running => 'You both ran',
    ActivityKind.walking => 'You both walked',
    ActivityKind.pickleball => 'Both played pickleball',
    ActivityKind.padel => 'Both played padel',
    ActivityKind.tennis => 'Both played tennis',
    ActivityKind.badminton => 'Both played badminton',
    ActivityKind.cycling => 'You both rode',
    ActivityKind.spinClass => 'Met at spin class',
    ActivityKind.yoga => 'Met through yoga',
    ActivityKind.strengthTraining => 'Met through strength',
    ActivityKind.pubQuiz => 'Met at pub quiz',
    ActivityKind.barCrawl => 'Met on bar crawl',
    ActivityKind.dinner => 'Met at dinner',
    ActivityKind.singlesMixer => 'Met at a mixer',
    ActivityKind.openActivity => 'Met at an event',
  };
}

String chatShareCardTitleFor(Event? event) {
  if (event == null) return 'After the event';
  return 'After ${event.eventFormat.eventTitleLabel.toLowerCase()}';
}

String chatEmptyThreadMessageFor({
  required Event? event,
  required String otherName,
  ChatConversationContext conversationContext = ChatConversationContext.match,
}) {
  final eventName = event?.title ?? 'the event';
  switch (conversationContext) {
    case ChatConversationContext.contactedHost:
      return 'Ask $otherName about $eventName.';
    case ChatConversationContext.attendeeInquiry:
      return 'Reply to $otherName about $eventName.';
    case ChatConversationContext.crossPathsEventPlan:
      return 'Make a plan with $otherName for $eventName.';
    case ChatConversationContext.match:
      break;
  }
  if (event == null) return 'Say hi to $otherName!';
  return '${_emptyThreadContextLead(event)}. Say hi to $otherName!';
}

String _emptyThreadContextLead(Event event) {
  final title = event.title;
  return switch (event.activityKind) {
    ActivityKind.socialRun || ActivityKind.running => 'You both ran $title',
    ActivityKind.walking => 'You both walked $title',
    ActivityKind.pickleball => 'You both played pickleball at $title',
    ActivityKind.padel => 'You both played padel at $title',
    ActivityKind.tennis => 'You both played tennis at $title',
    ActivityKind.badminton => 'You both played badminton at $title',
    ActivityKind.cycling => 'You both rode $title',
    ActivityKind.spinClass ||
    ActivityKind.yoga ||
    ActivityKind.strengthTraining ||
    ActivityKind.pubQuiz ||
    ActivityKind.barCrawl ||
    ActivityKind.dinner ||
    ActivityKind.singlesMixer ||
    ActivityKind.openActivity => 'You both met at $title',
  };
}
