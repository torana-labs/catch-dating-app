import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('everyone who came is one group, however often it is asked for, and '
      'its name fits', () async {
    final groups = _Groups();
    final event = todayEvent('trivia', start: DateTime(2026, 10, 27, 19, 30));
    for (var press = 0; press < 2; press++) {
      await expectLater(
        HostSavedGroupCommands(
          groups,
        ).saveAttended(event: event, name: 'Came to ${'a' * 120}'),
        throwsStateError,
      );
    }

    expect(groups.requestIds.toSet(), hasLength(1));
    expect(groups.requestIds, hasLength(2));
    expect(groups.names.first, hasLength(HostSavedGroupCommands.nameLength));
    final rule = groups.definitions.first.predicates.single;
    expect(rule, isA<HostSavedAudienceAttendedEvent>());
    expect((rule as HostSavedAudienceAttendedEvent).eventId, 'trivia');
  });
}

class _Groups extends Fake implements HostSavedAudienceRepository {
  final requestIds = <String>[];
  final names = <String>[];
  final definitions = <HostSavedAudienceDefinition>[];

  @override
  Future<HostSavedAudience> upsertSavedAudience({
    required String organizerId,
    required String requestId,
    required String name,
    required HostSavedAudienceDefinition definition,
    String? audienceId,
    int? expectedRevision,
  }) async {
    requestIds.add(requestId);
    names.add(name);
    definitions.add(definition);
    throw StateError('not answered');
  }
}
