import 'package:catch_audience/domain/crm/crm_response_fields.dart';

/// Why a person was sent a message nobody typed into their conversation.
enum HostContactMessageKind { eventUpdate, campaign, followerUpdate, automatic }

enum HostContactMessageChannel { app, whatsapp }

/// Whether it reached them. [unconfirmed] means the provider never said.
enum HostContactMessageDelivery { sent, failed, unconfirmed }

/// One message a person was sent with others, or automatically.
class HostContactMessage {
  const HostContactMessage({
    required this.messageId,
    required this.kind,
    required this.channel,
    required this.name,
    required this.text,
    required this.recipientCount,
    required this.delivery,
    required this.sentAt,
  });

  factory HostContactMessage.fromMap(Map<Object?, Object?> map) =>
      HostContactMessage(
        messageId: crmRequiredString(map, 'messageId'),
        kind: crmEnumByName(
          HostContactMessageKind.values,
          crmRequiredString(map, 'kind'),
          'contact message kind',
        ),
        channel: crmEnumByName(
          HostContactMessageChannel.values,
          crmRequiredString(map, 'channel'),
          'contact message channel',
        ),
        name: crmNullableString(map['name']),
        text: crmNullableString(map['text']),
        recipientCount: map['recipientCount'] == null
            ? null
            : crmRequiredInt(map, 'recipientCount'),
        delivery: crmEnumByName(
          HostContactMessageDelivery.values,
          crmRequiredString(map, 'delivery'),
          'contact message delivery',
        ),
        sentAt: crmRequiredDateTimeFromMillis(map, 'sentAtMillis'),
      );

  final String messageId;
  final HostContactMessageKind kind;
  final HostContactMessageChannel channel;

  /// The event, campaign or automation it belongs to.
  final String? name;

  /// The words, or null when they were not kept.
  final String? text;

  /// How many people it went to, when that is on record.
  final int? recipientCount;
  final HostContactMessageDelivery delivery;
  final DateTime sentAt;
}

/// The group and automatic messages one person was sent, oldest first.
class HostContactMessages {
  const HostContactMessages({required this.messages, required this.partial});

  factory HostContactMessages.fromCallableData(Object? data) {
    final map = crmRequiredMap(data, 'contact messages');
    return HostContactMessages(
      messages: List.unmodifiable(
        crmMapList(
          map['messages'],
          'contact messages',
        ).map(HostContactMessage.fromMap),
      ),
      partial: crmRequiredBool(map, 'partial'),
    );
  }

  final List<HostContactMessage> messages;

  /// A source could not be read, or held more than the list shows.
  final bool partial;
}
