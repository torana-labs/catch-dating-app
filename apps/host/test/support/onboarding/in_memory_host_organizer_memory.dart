import 'package:catch_host_app/organizer/selection/host_organizer_memory.dart';

/// A [HostOrganizerMemory] that keeps each account's last organizer in
/// [choices] instead of on the device.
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
