import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_tags.dart';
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
  const HostEventStaffController(this._ref);

  final Ref _ref;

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
    final staff = await _ref
        .read(hostEventStaffRepositoryProvider)
        .grant(
          eventId: eventId,
          phoneNumber: phoneNumber,
          expiresAt: window.expiresFrom(_ref.read(appClockProvider).now()),
          role: role,
        );
    tags.invalidate({OrganizerTags.eventStaff(eventId)});
    return staff;
  }

  Future<HostEventStaffList> revoke({
    required String eventId,
    required HostEventStaffMember member,
  }) async {
    final tags = _ref.read(cacheTagsProvider);
    final staff = await _ref
        .read(hostEventStaffRepositoryProvider)
        .revoke(eventId: eventId, member: member);
    tags.invalidate({OrganizerTags.eventStaff(eventId)});
    return staff;
  }
}
