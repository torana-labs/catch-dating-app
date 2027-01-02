import 'dart:convert';

import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/cryptography/sha256_digest.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_movement_fixtures.dart';

/// The departed movement fixture with the host settings review its session
/// carries, as the host reads it in practice tools.
Map<String, Object?> lateJoinBootstrap(String name) {
  final raw = movementBootstrap(name);
  final session = raw['session']! as Map<String, Object?>;
  final review = raw['movementReview']! as Map<String, Object?>;
  final staff = raw['staffReview']! as Map<String, Object?>;
  final id = session['id']! as String;
  final start = 0;
  final minutes = (session['setup']! as Map)['durationMinutes']! as int;
  final groups = [
    for (final group in staff['groups']! as List)
      {
        'groupId': (group as Map)['groupId'],
        'label': group['label'],
        'preference': {'kind': 'inherit'},
        'effective': null,
        'status': 'unconfigured',
        'origin': 'none',
        'setup': {
          'eventEnd': start + minutes * 60000,
          'destinations': (review['progress']! as Map)['destinations'],
        },
      },
  ];
  raw['settingsReview'] = {
    'context': {
      'mode': 'rehearsal',
      'rehearsalId': id,
      'virtualEventId': 'practice:${sha256Digest(jsonEncode(id))}',
      'clockId': staff['clockId'],
    },
    'setupRevision': session['setupRevision'],
    'runtimeRevision': session['runtimeRevision'],
    'serverTime': 1000,
    'sourceHash': 'a' * 64,
    'canConfigure': true,
    'runtime': null,
    'suggested': {
      'kind': 'lateJoin',
      'version': 1,
      'setting': {'kind': 'enabled', 'authority': 'executeWithinPolicy'},
      'config': {
        'destination': {'kind': 'confirmedGroupProgress'},
        'cutoff': {'kind': 'eventEnd'},
        'maxMessagesPerEpisode': 3,
        'minimumMinutesBetweenMessages': 10,
        'updateOn': 'materialGuidanceChange',
        'unanswered': 'keepUnknownUntilCutoff',
      },
    },
    'groups': groups,
  };
  return raw;
}

/// A practice run with a group on the move, as the movement sample [name] has it.
EventRehearsalBootstrap lateJoinSnapshot(String name) =>
    EventRehearsalBootstrap.fromCallableData(lateJoinBootstrap(name));

/// The same run, whose first guest has automatic messages on.
EventRehearsalBootstrap lateJoinAutomaticSnapshot(String name) {
  final raw = lateJoinBootstrap(name);
  (((raw['actors']! as List).first as Map)
          .cast<String, Object?>())['assistanceAutomation'] =
      practiceAutomation();
  return EventRehearsalBootstrap.fromCallableData(raw);
}
