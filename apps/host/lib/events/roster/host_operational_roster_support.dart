part of 'host_operational_roster_section.dart';

String? _nullableText(String value) {
  final normalized = value.trim();
  return normalized.isEmpty ? null : normalized;
}

/// A guest typed by hand, and the key that try is sent under.
typedef HostManualGuest = ({EventAttendeeImportRow row, String importKey});

/// The key to send [row] under. Sending the [last] try again unchanged keeps
/// its key, so a guest who was added after all isn't added twice.
HostManualGuest hostManualGuest(
  EventAttendeeImportRow row, {
  HostManualGuest? last,
}) => last != null && jsonEncode(last.row) == jsonEncode(row)
    ? last
    : (
        row: row,
        importKey:
            'host-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      );

String _newProviderSyncOperationId() =>
    'provider_sync_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
