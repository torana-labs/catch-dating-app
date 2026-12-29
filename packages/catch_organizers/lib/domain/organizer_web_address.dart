import 'package:flutter/foundation.dart';

/// Where an organizer's own web address stands.
enum WebAddressStatus {
  /// The owner still has to add the records.
  waiting,

  /// The records are there; the address is being set up.
  settingUp,
  live,

  /// It was live, and its records went missing.
  stopped,
  paused,
  failed,

  /// Removed, or nobody added the records in time.
  ended;

  static WebAddressStatus fromWire(Object? value) => switch (value) {
    'pendingDns' => waiting,
    'verified' || 'provisioning' => settingUp,
    'active' => live,
    'lapsed' => stopped,
    'suspended' => paused,
    'failed' => failed,
    'removed' || 'expired' => ended,
    _ => throw const FormatException('Unknown web address status.'),
  };
}

/// What keeps the address from going live.
enum WebAddressProblem {
  ownershipMissing,
  routingMissing,
  routingElsewhere,
  behindProxy,
  certificateBlocked,
  provider,
  tooLate,
  review,
  paused;

  static WebAddressProblem? fromWire(Object? value) => switch (value) {
    null => null,
    'dnsTxtMissing' => ownershipMissing,
    'dnsCnameMissing' => routingMissing,
    'dnsCnameMismatch' => routingElsewhere,
    'otherCdnDetected' => behindProxy,
    'caaBlocked' => certificateBlocked,
    'providerError' => provider,
    'leaseExpired' => tooLate,
    'heldForReview' => review,
    'suspended' => paused,
    _ => throw const FormatException('Unknown web address problem.'),
  };
}

enum WebAddressRecordType {
  cname,
  txt,

  /// A forwarding rule at the registrar rather than a DNS record.
  forward;

  static WebAddressRecordType fromWire(Object? value) => switch (value) {
    'CNAME' => cname,
    'TXT' => txt,
    'redirect' => forward,
    _ => throw const FormatException('Unknown web address record.'),
  };
}

/// One thing the owner adds where they bought the address.
@immutable
class WebAddressRecord {
  const WebAddressRecord({
    required this.type,
    required this.name,
    required this.value,
  });

  factory WebAddressRecord.fromJson(Map<Object?, Object?> json) =>
      WebAddressRecord(
        type: WebAddressRecordType.fromWire(json['type']),
        name: json['name']! as String,
        value: json['value']! as String,
      );

  final WebAddressRecordType type;

  /// The full name, as in `_catch-verify.www.example.com`.
  final String name;
  final String value;
}

@immutable
class OrganizerWebAddress {
  const OrganizerWebAddress({
    required this.hostname,
    required this.registrableDomain,
    required this.status,
    required this.generation,
    required this.records,
    this.problem,
    this.liveUrl,
    this.addBy,
    this.removedAt,
  });

  factory OrganizerWebAddress.fromJson(Map<Object?, Object?> json) =>
      OrganizerWebAddress(
        hostname: json['hostname']! as String,
        registrableDomain: json['registrableDomain']! as String,
        status: WebAddressStatus.fromWire(json['status']),
        generation: json['generation']! as int,
        records: [
          for (final item in json['dnsInstructions']! as List<Object?>)
            WebAddressRecord.fromJson(item! as Map<Object?, Object?>),
        ],
        problem: WebAddressProblem.fromWire(json['problemCode']),
        liveUrl: json['liveUrl'] as String?,
        addBy: _time(json['pendingExpiresAtMillis']),
        removedAt: _time(json['lapseRemovalAtMillis']),
      );

  final String hostname;

  /// The address without its first part, as the owner bought it.
  final String registrableDomain;
  final WebAddressStatus status;

  /// Names this try at the address, so an old screen can't change a new one.
  final int generation;
  final List<WebAddressRecord> records;
  final WebAddressProblem? problem;
  final String? liveUrl;

  /// When a waiting address is given up.
  final DateTime? addBy;

  /// When a stopped address is removed.
  final DateTime? removedAt;

  static DateTime? _time(Object? millis) =>
      millis is int ? DateTime.fromMillisecondsSinceEpoch(millis) : null;
}

/// The organizer's own web address and what the reader may do about it.
@immutable
class WebAddressStanding {
  const WebAddressStanding({
    required this.available,
    required this.canManage,
    this.address,
  });

  factory WebAddressStanding.fromResponse(
    Object? data, {
    required String organizerId,
  }) {
    if (data is! Map || data['organizerId'] != organizerId) {
      throw const FormatException('Invalid web address answer.');
    }
    final domain = data['domain'];
    return WebAddressStanding(
      available: data['manageBlockedReason'] != 'featureDisabled',
      canManage: data['canManage'] == true,
      address: domain == null
          ? null
          : OrganizerWebAddress.fromJson(domain as Map<Object?, Object?>),
    );
  }

  /// Web addresses are switched on.
  final bool available;
  final bool canManage;
  final OrganizerWebAddress? address;
}
