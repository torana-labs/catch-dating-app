import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_event_staff_controller.g.dart';

@riverpod
HostEventStaffController hostEventStaffController(Ref ref) =>
    HostEventStaffController(ref);

/// Each action reads the repository before its request starts and touches
/// the Ref no more once it waits, so an auto-disposed provider read without a
/// listener can go away mid-request safely.
class HostEventStaffController {
  HostEventStaffController(this._ref);

  final Ref _ref;

  /// One change after another, so the list the last one returns holds them all.
  final _changes = WritesInTurn<HostEventStaffList>();

  /// Copies the link staff open the door with.
  static final copyLinkMutation = Mutation<void>();

  Future<HostEventStaffList> list({
    required String organizerId,
    required String eventId,
  }) => _ref
      .read(hostEventStaffRepositoryProvider)
      .listStaff(organizerId: organizerId, eventId: eventId);

  Future<HostEventStaffList> grant({
    required String eventId,
    required String phoneNumber,
    required HostEventStaffGrantWindow window,
    HostEventStaffRole role = HostEventStaffRole.checkInOperator,
  }) async {
    final tags = _ref.read(cacheTagsProvider);
    final repository = _ref.read(hostEventStaffRepositoryProvider);
    final expiresAt = window.expiresFrom(_ref.read(appClockProvider).now());
    return _changes.run(() async {
      final staff = await repository.grant(
        eventId: eventId,
        phoneNumber: phoneNumber,
        expiresAt: expiresAt,
        role: role,
      );
      tags.invalidate({OrganizerTags.eventStaff(eventId)});
      return staff;
    }, action: (eventId, phoneNumber, window, role));
  }

  Future<HostEventStaffList> revoke({
    required String eventId,
    required HostEventStaffMember member,
  }) async {
    final tags = _ref.read(cacheTagsProvider);
    final repository = _ref.read(hostEventStaffRepositoryProvider);
    return _changes.run(() async {
      final staff = await repository.revoke(eventId: eventId, member: member);
      tags.invalidate({OrganizerTags.eventStaff(eventId)});
      return staff;
    }, action: (eventId, member.uid));
  }
}
