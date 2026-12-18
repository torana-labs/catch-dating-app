import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'host_organizer_memory.g.dart';

/// The organizer each account last chose on this device, so Host reopens
/// where the person left off.
///
/// It only remembers a choice: an organizer the account can no longer
/// operate is ignored when the list resolves.
abstract interface class HostOrganizerMemory {
  Future<String?> lastOrganizer(String uid);
  Future<void> remember(String uid, String organizerId);
}

/// [HostOrganizerMemory] on the device's shared preferences, one key per
/// account.
///
/// A store failure never stops Host: it is logged, a failed read remembers
/// nothing, and a failed write leaves the last choice as it was.
final class SharedPreferencesHostOrganizerMemory
    implements HostOrganizerMemory {
  const SharedPreferencesHostOrganizerMemory({required this.errorLogger});

  static const storageKeyPrefix = 'host_last_organizer_v1_';

  final ErrorLogger errorLogger;

  static const _readContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'read the last chosen organizer',
    resource: 'shared_preferences',
  );

  static const _writeContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'remember the chosen organizer',
    resource: 'shared_preferences',
  );

  @override
  Future<String?> lastOrganizer(String uid) async {
    String? organizerId;
    await runLoggingAppErrors(
      () => withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        organizerId = preferences.getString('$storageKeyPrefix$uid');
      }, context: _readContext),
      context: _readContext,
      logError: errorLogger,
    );
    final trimmed = organizerId?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<void> remember(String uid, String organizerId) async {
    await runLoggingAppErrors(
      () => withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString('$storageKeyPrefix$uid', organizerId);
      }, context: _writeContext),
      context: _writeContext,
      logError: errorLogger,
    );
  }
}

/// [HostOrganizerMemory] held in memory, for previews and tests.
final class InMemoryHostOrganizerMemory implements HostOrganizerMemory {
  InMemoryHostOrganizerMemory([Map<String, String>? choices])
    : choices = {...?choices};

  final Map<String, String> choices;

  @override
  Future<String?> lastOrganizer(String uid) async => choices[uid];

  @override
  Future<void> remember(String uid, String organizerId) async =>
      choices[uid] = organizerId;
}

// keepalive: account-free: one stateless store serves every account; each
// read and write names its uid.
@Riverpod(keepAlive: true)
HostOrganizerMemory hostOrganizerMemory(Ref ref) =>
    SharedPreferencesHostOrganizerMemory(
      errorLogger: ref.watch(errorLoggerProvider),
    );
