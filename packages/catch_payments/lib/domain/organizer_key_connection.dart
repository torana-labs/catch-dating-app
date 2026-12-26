import 'package:meta/meta.dart';

/// A payment provider the organizer connects by pasting a secret key from
/// their own merchant dashboard, rather than through OAuth: Khalti now, eSewa
/// next (#2716). Guests pay the organizer's account directly.
enum OrganizerKeyPaymentProvider {
  khalti(countries: {'NP'});

  const OrganizerKeyPaymentProvider({required this.countries});

  /// The ISO countries the provider serves, exactly as the provider's
  /// `countries` in `contracts/catalogs/payments.json`; a test keeps the two
  /// equal.
  final Set<String> countries;

  /// The key-based providers an organizer in [countryIsoCode] can connect,
  /// in display order.
  /// @feature payment-method-suggestions
  static List<OrganizerKeyPaymentProvider> forCountry(String countryIsoCode) =>
      [
        for (final provider in values)
          if (provider.countries.contains(countryIsoCode)) provider,
      ];
}

/// What a connection callable is asked to do.
enum OrganizerKeyConnectionAction { connect, list, check, disconnect }

enum OrganizerKeyConnectionStatus {
  connecting,
  ready,
  needsAttention,
  disconnected,
}

enum OrganizerKeyConnectionMode { test, live }

/// One of the organizer's key-based provider connections. The secret key is
/// never part of it: the server keeps the key and returns only this status.
@immutable
class OrganizerKeyConnection {
  const OrganizerKeyConnection({
    required this.connectionId,
    required this.status,
    required this.mode,
    this.lastErrorCode,
  });

  final String connectionId;
  final OrganizerKeyConnectionStatus status;
  final OrganizerKeyConnectionMode mode;
  final String? lastErrorCode;

  /// The connection can still take new checkouts or be repaired.
  bool get live => status != OrganizerKeyConnectionStatus.disconnected;

  bool get ready => status == OrganizerKeyConnectionStatus.ready;

  /// The provider stopped accepting the saved key (`keyRejected`) or the
  /// connection otherwise cannot take payments; a fresh key fixes it.
  bool get needsAttention =>
      status == OrganizerKeyConnectionStatus.needsAttention;

  @override
  bool operator ==(Object other) =>
      other is OrganizerKeyConnection &&
      other.connectionId == connectionId &&
      other.status == status &&
      other.mode == mode &&
      other.lastErrorCode == lastErrorCode;

  @override
  int get hashCode => Object.hash(connectionId, status, mode, lastErrorCode);
}

/// The provider refused the pasted key on connect: it is mistyped, a test
/// key, or not a secret key at all. Nothing was saved.
final class OrganizerKeyRejectedException implements Exception {
  const OrganizerKeyRejectedException(this.provider);

  final OrganizerKeyPaymentProvider provider;
}
