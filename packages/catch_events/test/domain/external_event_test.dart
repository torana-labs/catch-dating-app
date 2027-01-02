import 'package:catch_events/domain/external_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an imported event says the day and time where it takes place', () {
    final start = DateTime.utc(2026, 11, 28, 11, 15).toLocal();
    final event = ExternalEvent(
      id: 'swim',
      canonicalHostId: 'host-swim',
      compatibilityOrganizerId: 'club-swim',
      title: 'Sunrise swim',
      description: 'A swim before breakfast.',
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
      timezone: 'Pacific/Kiritimati',
      meetingPoint: 'The old jetty',
      latitude: 1.9884,
      longitude: -157.4750,
      activityKind: ActivityKind.openActivity,
      interactionModel: EventInteractionModel.freeFormMixer,
      status: 'active',
      publicationStatus: 'public',
      citySlug: 'kiritimati',
      externalLinks: const [],
    );
    final there = event.localStartTime;
    expect((there.day, there.hour, there.minute), (29, 1, 15));
    expect(event.copyWith(timezone: null).localStartTime, event.startTime);
  });
}
