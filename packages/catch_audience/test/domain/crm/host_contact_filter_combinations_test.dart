import 'dart:io';

import 'package:catch_audience/data/read_models/host_contact_summary_reads.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Segment = HostAudienceSegment;

void main() {
  late HostContactSummaryReads reads;

  setUp(() async {
    final db = FakeFirebaseFirestore();
    reads = HostContactSummaryReads(
      ScopedReadModelReader(db, family: hostReadModels, actorId: () => 'host'),
    );
    await db.collection('hostDirectorySummaries').doc('org').set({
      'organizerId': 'org',
      'contactSummaryVersion': 1,
      'projectionVersion': 1,
      'sourceCoverage': 'exact',
      'segmentCounts': {'regular': 2},
      'manualTagVocabulary': const <Object?>[],
      'summary': {'contactCount': 5},
    });
    final people = <String, (List<_Segment>, List<String>)>{
      'aanya': ([_Segment.regular, _Segment.reliableAttendee], ['crew']),
      'dev': ([_Segment.regular], ['snacks']),
      'kabir': ([_Segment.newToOrganizer, _Segment.reliableAttendee], ['crew']),
      'rhea': ([_Segment.regular, _Segment.needsConfirmation], const []),
      'tara': (const [], ['photos']),
    };
    var seen = 100;
    for (final MapEntry(key: id, value: (segments, tags)) in people.entries) {
      await db.collection('hostContactSummaries').doc(id).set({
        'organizerId': 'org',
        'version': 1,
        'searchName': id,
        'lastSeenAtMillis': seen--,
        'manualTagIds': tags,
        'row': {
          'contactId': id,
          'displayName': id,
          'phoneE164': null,
          'email': null,
          'identityState': 'unlinked',
          'identityConfidence': 'none',
          'ambiguousCandidateCount': 0,
          'attendedEventCount': 1,
          'expectedEventCount': 1,
          'lastAttendedAtMillis': null,
          'segmentIds': [for (final segment in segments) segment.wireValue],
          'manualTags': const <Object?>[],
          'whatsappStatus': 'unknown',
          'whatsappAdminSuppressed': false,
          'smsStatus': 'unknown',
          'sourceCoverage': 'exact',
          'revision': 1,
        },
      });
    }
  });

  Future<List<String>> listed(HostAudienceQuery query) async {
    final pages = await reads
        .watchPages('org', query: query, pageSize: 30)
        .pages
        .first;
    return [for (final person in pages.items) person.contactId];
  }

  test('any one of the tags is enough', () async {
    expect(
      await listed(const HostAudienceQuery(manualTagIds: {'crew', 'snacks'})),
      ['aanya', 'dev', 'kabir'],
    );
  });

  test('a tag and a segment must both hold', () async {
    expect(
      await listed(
        const HostAudienceQuery(
          segment: _Segment.regular,
          manualTagIds: {'crew', 'snacks'},
        ),
      ),
      ['aanya', 'dev'],
    );
  });

  test('segments about the same thing are either, others are both', () async {
    expect(
      await listed(
        const HostAudienceQuery(
          segments: {_Segment.reliableAttendee, _Segment.needsConfirmation},
        ),
      ),
      ['aanya', 'kabir', 'rhea'],
    );
    expect(
      await listed(
        const HostAudienceQuery(
          segment: _Segment.regular,
          segments: {_Segment.reliableAttendee, _Segment.needsConfirmation},
        ),
      ),
      ['aanya', 'rhea'],
    );
    expect(
      await listed(
        const HostAudienceQuery(
          segment: _Segment.regular,
          segments: {_Segment.reliableAttendee},
          manualTagIds: {'crew', 'snacks'},
        ),
      ),
      ['aanya'],
    );
  });

  test('only everyone or one segment has a kept count', () {
    expect(
      HostContactDirectory.countable(
        const HostAudienceQuery(
          segment: _Segment.regular,
          segments: {_Segment.reliableAttendee},
        ),
      ),
      isFalse,
    );
    expect(
      HostContactDirectory.countable(
        const HostAudienceQuery(manualTagIds: {'crew'}),
      ),
      isFalse,
    );
    expect(
      HostContactDirectory.countable(
        const HostAudienceQuery(segments: {_Segment.regular}),
      ),
      isTrue,
    );
  });

  test('the groups are the server’s, so an export or a saved group holds '
      'the people the list shows', () {
    final source = File(
      '../../functions/src/domain/audience/organizerContactFilters.ts',
    ).readAsStringSync();
    final start = source.indexOf('organizerContactFilterGroups:');
    final body = source.substring(
      source.indexOf('= [', start) + 3,
      source.indexOf('\n];', start),
    );
    final server = [
      for (final group in RegExp(r'\[([^\]]+)\]').allMatches(body))
        [for (final id in RegExp('"([a-z_]+)"').allMatches(group[1]!)) id[1]],
    ];
    expect([
      for (final group in HostAudienceFilterGroup.values)
        [for (final segment in group.segments) segment.wireValue],
    ], server);
    expect(
      HostAudienceFilterGroup.values.expand((group) => group.segments).toSet(),
      _Segment.values.toSet(),
    );
  });
}
