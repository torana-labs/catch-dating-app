import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/persistence/host_last_organizer_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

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

/// [HostOrganizerMemory] on the device, through [HostLastOrganizerStore].
///
/// A store failure never stops Host: it is logged, a failed read remembers
/// nothing, and a failed write leaves the last choice as it was.
final class DeviceHostOrganizerMemory implements HostOrganizerMemory {
  const DeviceHostOrganizerMemory({
    required this.errorLogger,
    this.store = const HostLastOrganizerStore(),
  });

  final ErrorLogger errorLogger;
  final HostLastOrganizerStore store;

  @override
  Future<String?> lastOrganizer(String uid) async {
    String? organizerId;
    await runLoggingAppErrors(
      () async => organizerId = await store.read(uid),
      context: HostLastOrganizerStore.readContext,
      logError: errorLogger,
    );
    return organizerId;
  }

  @override
  Future<void> remember(String uid, String organizerId) async {
    await runLoggingAppErrors(
      () => store.write(uid, organizerId),
      context: HostLastOrganizerStore.writeContext,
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
    DeviceHostOrganizerMemory(errorLogger: ref.watch(errorLoggerProvider));
