import 'package:catch_live/domain/event_rehearsal.dart';

import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';

/// Six made-up guests at two tables: one with a detail missing, a guest list
/// still to check, and one suggested group change waiting to be published.
EventRehearsalBootstrap practiceStepsRehearsal() {
  const names = ['Maya', 'Dev', 'Rhea', 'Tara', 'Kabir', 'Meher'];
  String id(int index) => 'actor-0${index + 1}';
  String table(int index) => index < 3 ? 'table-1' : 'table-2';
  final wire = practiceBootstrap(
    actors: [
      for (final (index, name) in names.indexed)
        {
          ...practiceActor(),
          'actorId': id(index),
          'displayName': name,
          'status': 'present',
          'layoutUnitId': table(index),
          if (index == 0)
            'requiredData': {
              'sourceHash': 'a' * 64,
              'profileRevision': 0,
              'requestRevision': 0,
              'availableFieldIds': ['displayName', 'dietaryAndSeatingNotes'],
              'completedFieldIds': ['displayName'],
              'request': null,
            },
        },
    ],
  );
  (wire['session']! as Map)['actorCount'] = names.length;
  wire['allocationReview'] = {
    'revision': 0,
    'unitIds': ['table-1', 'table-2'],
    'assignments': [
      for (var index = 0; index < names.length; index++)
        {'attendeeId': id(index), 'unitId': table(index)},
    ],
    'proposals': [
      {
        'proposalId': 'proposal-1',
        'attendeeIds': [id(1)],
        'targetUnitId': 'table-2',
        'baseRevision': 0,
        'status': 'pending',
        'decisionId': null,
        'publishedRevision': null,
        'proposedAt': 1000,
        'publishedAt': null,
      },
    ],
  };
  wire['rosterReview'] = {
    'sourceId': 'practice-roster:one',
    'sourceRevision': 1,
    'status': 'pending',
    'reconciliationRevision': 0,
    'reconciledAt': null,
    'importedCount': names.length,
    'duplicateCount': 1,
    'ambiguousCount': 0,
    'failedCount': 0,
    'rows': [
      for (var index = 0; index < names.length; index++)
        {
          'rowId': 'source-row:${id(index)}',
          'outcome': 'imported',
          'actorId': id(index),
        },
      {
        'rowId': 'source-row:duplicate',
        'outcome': 'duplicate',
        'actorId': id(0),
      },
    ],
  };
  return EventRehearsalBootstrap.fromCallableData(wire);
}
