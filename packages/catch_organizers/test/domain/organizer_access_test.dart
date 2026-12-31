import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each host holds their own list, and nothing when not named', () {
    final access = OrganizerAccess.fromOrganizer(const {
      'hostPermissions': {
        'kabir': ['events', 'door'],
      },
    });
    expect(access.isUnchecked, isFalse);
    expect(access.hostCan('kabir'), {
      OrganizerPermission.events,
      OrganizerPermission.door,
    });
    expect(access.hostCan('leena'), isEmpty);
  });

  test(
    'an organizer from before permissions still needs its owner to check',
    () {
      final access = OrganizerAccess.fromOrganizer(const {'name': 'Sea Face'});
      expect(access.isUnchecked, isTrue);
      expect(access.hostCan('kabir'), OrganizerPermission.beforePermissions);
    },
  );

  test('no limit on agents, a limit and off are three different things', () {
    final access = OrganizerAccess.fromOrganizer(const {
      'hostAgentPermissions': {
        'kabir': ['messages'],
        'leena': <String>[],
      },
    });
    expect(access.agentLimit('kabir'), {
      OrganizerPermission.guests,
      OrganizerPermission.messages,
    });
    expect(access.agentLimit('leena'), isEmpty);
    expect(access.agentLimit('omar'), isNull);
  });
}
