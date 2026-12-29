import 'package:catch_audience/data/read_models/host_contact_summary_reads.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pages have stable ties and never include another organizer', () async {
    final db = FakeFirebaseFirestore();
    final reader = ScopedReadModelReader(
      db,
      family: hostReadModels,
      actorId: () => 'host',
    );
    for (final id in ['a', 'b', 'c']) {
      await db.collection('hostContactSummaries').doc(id).set({
        'organizerId': 'org',
        'version': 1,
        'lastSeenAtMillis': 10,
      });
    }
    await db.collection('hostContactSummaries').doc('foreign').set({
      'organizerId': 'other',
      'version': 1,
      'lastSeenAtMillis': 20,
    });
    final first = await reader.page(
      collection: 'hostContactSummaries',
      scopeId: 'org',
      orderField: 'lastSeenAtMillis',
      descending: true,
      queryKey: 'all',
      limit: 2,
    );
    expect(first.documents.length, 2);
    expect(first.nextCursor, isNotNull);
    // The fake SDK cannot cursor over FieldPath.documentId. The real SDK
    // continuation (including ties) is exercised in firestore.rules.test.cjs.
    expect(
      ReadModelCursor.decode(
        first.nextCursor,
        ReadModelCursor.scope('host', 'org', 'hostContactSummaries', 'all'),
      ),
      [10, 'b'],
    );
    await expectLater(
      reader.page(
        collection: 'hostContactSummaries',
        scopeId: 'other',
        orderField: 'lastSeenAtMillis',
        descending: true,
        queryKey: 'all',
        limit: 2,
        cursor: first.nextCursor,
      ),
      throwsFormatException,
    );
    await expectLater(
      reader.page(
        collection: 'hostContactSummaries',
        scopeId: 'org',
        orderField: 'lastSeenAtMillis',
        descending: true,
        queryKey: 'new',
        limit: 2,
        cursor: first.nextCursor,
      ),
      throwsFormatException,
    );
  });

  test('a read crossing an account switch never delivers its result', () async {
    final db = FakeFirebaseFirestore();
    var actor = 'first';
    final reader = ScopedReadModelReader(
      db,
      family: hostReadModels,
      actorId: () => actor,
    );
    final pending = reader.readiness('org');
    actor = 'second';
    await expectLater(pending, throwsStateError);
  });

  test(
    'a directory without its marker fails instead of reading a Function',
    () async {
      final db = FakeFirebaseFirestore();
      final reads = HostContactSummaryReads(
        ScopedReadModelReader(
          db,
          family: hostReadModels,
          actorId: () => 'host',
        ),
      );
      await expectLater(reads.watchDirectory('org'), emitsError(isStateError));
      await db.collection('hostDirectorySummaries').doc('org').set({
        'organizerId': 'org',
        'contactSummaryVersion': 0,
      });
      await expectLater(reads.watchDirectory('org'), emitsError(isStateError));
    },
  );
}
