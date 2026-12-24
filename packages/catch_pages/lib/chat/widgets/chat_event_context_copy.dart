import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/chat/chat_conversation_context.dart';
import 'package:catch_platform/time/time_formatters.dart';

/// How the two people in a one-to-one chat know each other: "You both ran",
/// "Event question".
String chatContextStampFor(
  AppLocalizations l10n,
  Event? event, {
  ChatConversationContext conversationContext = ChatConversationContext.match,
}) => switch (conversationContext) {
  ChatConversationContext.match => l10n.chatContextMet(
    activity: event?.activityKind.name ?? 'other',
  ),
  ChatConversationContext.crossPathsEventPlan => l10n.chatContextPlan,
  ChatConversationContext.contactedHost ||
  ChatConversationContext.attendeeInquiry => l10n.chatContextQuestion,
};

/// The first line of a one-to-one chat: how the two people know each other,
/// then the event's date. The top bar names the event, so this never does.
///
/// [firstDay] is the day of the first message. When the event was that day
/// the date is left out, because the day line right below already shows it.
String chatContextLineFor(
  AppLocalizations l10n,
  Event? event, {
  ChatConversationContext conversationContext = ChatConversationContext.match,
  DateTime? firstDay,
}) {
  final stamp = chatContextStampFor(
    l10n,
    event,
    conversationContext: conversationContext,
  );
  if (event == null) return stamp;
  final date = AppTimeFormatters.weekdayDayMonth(event.startTime);
  if (firstDay != null && date == AppTimeFormatters.weekdayDayMonth(firstDay)) {
    return stamp;
  }
  return l10n.chatContextOnDate(context: stamp, date: date);
}

/// What to write in a chat nobody has written in yet. A match needs no more
/// than "Say hi".
String? chatEmptyThreadMessageFor(
  AppLocalizations l10n,
  ChatConversationContext conversationContext,
) => switch (conversationContext) {
  ChatConversationContext.contactedHost => l10n.chatEmptyAskHost,
  ChatConversationContext.attendeeInquiry => l10n.chatEmptyReplyGuest,
  ChatConversationContext.crossPathsEventPlan => l10n.chatEmptyPlan,
  ChatConversationContext.match => null,
};

String chatShareCardTitleFor(Event? event) {
  if (event == null) return 'After the event';
  return 'After ${event.eventFormat.eventTitleLabel.toLowerCase()}';
}
