import 'package:flutter/foundation.dart';

/// One reviewed offer, by its ids and the version the host saw.
typedef HostOfferVersion = ({
  String offerId,
  String organizerId,
  String eventId,
  String contactId,
  int revision,
  int generation,
});

/// Where a payment request can go.
enum HostPaymentRequestLane { email, whatsapp }

/// What sending does, or did, in one lane. Names are the server's.
enum HostPaymentRequestStatus {
  /// A preview: sending would reach the guest here.
  ready,

  /// Sent, or on its way.
  queued,

  /// This offer was already requested here; nothing more is sent.
  alreadyRequested,

  /// No address, or the guest opted out.
  unreachable,

  /// This way of paying cannot be sent here.
  notSupported,

  /// The lane is not switched on.
  off,
}

/// A request to pay for one offer, sent by the platform for the organizer:
/// before it is sent, its words and where it can go; after, where it went.
@immutable
class HostOfferPaymentRequest {
  const HostOfferPaymentRequest({required this.lanes, this.message});

  /// Parses `sendEventOfferPaymentRequest`'s answer about [offerId].
  factory HostOfferPaymentRequest.fromCallableData(
    Object? value, {
    required String offerId,
  }) {
    if (value case {
      'offerId': final String answered,
      'lanes': final List<Object?> lanes,
    } when answered == offerId) {
      final message = value['message'];
      if (message is! String?) {
        throw const FormatException('Invalid payment request message.');
      }
      final parsed = <HostPaymentRequestLane, HostPaymentRequestStatus>{};
      for (final lane in lanes) {
        if (lane case {
          'lane': final String name,
          'status': final String status,
        }) {
          parsed[_named(HostPaymentRequestLane.values, name)] = _named(
            HostPaymentRequestStatus.values,
            status,
          );
        } else {
          throw const FormatException('Invalid payment request lane.');
        }
      }
      if (parsed.length != HostPaymentRequestLane.values.length) {
        throw const FormatException('Incomplete payment request lanes.');
      }
      return HostOfferPaymentRequest(
        lanes: Map.unmodifiable(parsed),
        message: message,
      );
    }
    throw const FormatException('Invalid payment request answer.');
  }

  final Map<HostPaymentRequestLane, HostPaymentRequestStatus> lanes;

  /// The words the guest gets; only a preview carries them.
  final String? message;

  List<HostPaymentRequestLane> lanesWith(HostPaymentRequestStatus status) => [
    for (final MapEntry(:key, :value) in lanes.entries)
      if (value == status) key,
  ];

  /// Whether the platform sends payment requests at all.
  bool get available =>
      lanes.values.any((status) => status != HostPaymentRequestStatus.off);

  /// The lanes the request went to, now or before.
  List<HostPaymentRequestLane> get sentTo => [
    for (final lane in HostPaymentRequestLane.values)
      if (lanes[lane] == HostPaymentRequestStatus.queued ||
          lanes[lane] == HostPaymentRequestStatus.alreadyRequested)
        lane,
  ];

  /// The same request with its [message] kept, once an answer without one
  /// says where it went.
  HostOfferPaymentRequest withMessage(String? message) =>
      HostOfferPaymentRequest(lanes: lanes, message: message);
}

T _named<T extends Enum>(List<T> values, String name) =>
    values.where((value) => value.name == name).firstOrNull ??
    (throw FormatException('Unknown payment request value: $name'));
