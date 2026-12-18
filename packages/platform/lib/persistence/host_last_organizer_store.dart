import 'package:catch_platform/errors/app_error_context.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The organizer each account last chose in Host on this device, one
/// shared-preferences key per account.
///
/// Reads and writes carry their [AppErrorContext]; the caller decides what a
/// failure means.
final class HostLastOrganizerStore {
  const HostLastOrganizerStore();

  static const storageKeyPrefix = 'host_last_organizer_v1_';

  static const readContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'read the last chosen organizer',
    resource: 'shared_preferences',
  );

  static const writeContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'remember the chosen organizer',
    resource: 'shared_preferences',
  );

  /// The organizer id stored for [uid], trimmed; null when none is stored.
  Future<String?> read(String uid) => withAppErrorContext(() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString('$storageKeyPrefix$uid')?.trim();
    return stored == null || stored.isEmpty ? null : stored;
  }, context: readContext);

  Future<void> write(String uid, String organizerId) =>
      withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString('$storageKeyPrefix$uid', organizerId);
      }, context: writeContext);
}
