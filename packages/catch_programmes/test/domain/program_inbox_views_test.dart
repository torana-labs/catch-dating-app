import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/data/program_inbox_views_repository.dart';
import 'package:catch_programmes/domain/program_inbox_views.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 11, 20, 10);
  int ms(Duration after) => now.add(after).millisecondsSinceEpoch;
  final hour = ms(const Duration(hours: 1));

  Map<String, Object?> access({
    String programId = 'p1',
    String role = 'staff',
    Map<String, int>? duties,
    int? expiresAt,
  }) => {
    'programId': programId,
    'organizerId': 'o1',
    'uid': 'u1',
    'ownerUid': 'owner',
    'role': role,
    'status': 'active',
    'activeFromMillis': 0,
    'expiresAtMillis': role == 'manager' ? null : expiresAt ?? hour,
    'duties': duties ?? {},
    'pickupAll': <String, int>{},
    'pickupScoped': <String, int>{},
    'hotelAll': <String, int>{},
    'hotelScoped': <String, int>{},
    'functionAll': <String, int>{},
    'functionScoped': <String, int>{},
    'workPickup': <String, int>{},
    'workHotel': <String, int>{},
    'workFunction': <String, int>{},
    'arrivalRoutes': <String, int>{},
    'tripRoutes': <String, int>{},
    'assignments': <Map<String, Object?>>[],
    'grantExpiresAtMillis': role == 'manager' ? null : hour,
    'revision': 1,
    'version': 1,
  };

  Map<String, Object?> thread(
    String id, {
    String programId = 'p1',
    String state = 'needsYou',
    required int lastMessageAt,
    int unread = 1,
    String? household = 'h1',
    int? windowEnds,
  }) => {
    'programId': programId,
    'organizerId': 'o1',
    'threadId': id,
    'householdId': household,
    'guestId': null,
    'displayName': 'Family $id',
    'sideLabel': 'Aditi',
    'unknownSender': household == null,
    'handledBy': 'assistant',
    'state': state,
    'language': null,
    'escalationReason': null,
    'lastMessagePreview': 'Is there a bus?',
    'lastMessageDirection': 'inbound',
    'lastMessageAuthor': 'guest',
    'lastMessageAtMillis': lastMessageAt,
    'lastInboundAtMillis': lastMessageAt,
    'serviceWindowExpiresAtMillis':
        windowEnds ?? lastMessageAt + const Duration(hours: 24).inMilliseconds,
    'unreadCount': unread,
    'householdLabel': household == null ? null : 'The Mehra family',
    'primaryContactName': 'Neha',
    'guestCount': 4,
    'revision': 2,
    'version': 1,
  };

  Map<String, Object?> message(
    String id,
    int at, {
    String author = 'guest',
    String? label,
    String programId = 'p1',
    String threadId = 'p1_h1',
  }) => {
    'programId': programId,
    'organizerId': 'o1',
    'threadId': threadId,
    'messageId': id,
    'direction': author == 'guest' ? 'inbound' : 'outbound',
    'kind': 'text',
    'text': 'Text $id',
    'author': author,
    'authorUid': author == 'planner' ? 'staff-1' : null,
    'authorLabel': label,
    'status': 'sent',
    'createdAtMillis': at,
  };

  Future<FakeFirebaseFirestore> seeded(Map<String, Object?> view) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('programAccessViews').doc('p1__u1').set(view);
    for (final row in [
      thread('p1_h1', lastMessageAt: ms(const Duration(minutes: -30))),
      thread(
        'p1_h2',
        state: 'handled',
        lastMessageAt: ms(const Duration(minutes: -10)),
        unread: 0,
      ),
      thread(
        'p1_h3',
        lastMessageAt: ms(const Duration(hours: -30)),
        household: null,
      ),
    ]) {
      await firestore
          .collection('programWhatsappThreadViews')
          .doc(row['threadId']! as String)
          .set(row);
    }
    for (final row in [
      message('m1', ms(const Duration(minutes: -40))),
      message(
        'm2',
        ms(const Duration(minutes: -35)),
        author: 'planner',
        label: 'Arjun',
      ),
      message('m3', ms(const Duration(minutes: -30))),
    ]) {
      await firestore
          .collection('programWhatsappMessages')
          .doc(row['messageId']! as String)
          .set(row);
    }
    await firestore.collection('programWhatsappMessages').doc('other').set({
      ...message('other', 1),
      'threadId': 'p1_h9',
    });
    for (final (id, order, archived) in [
      ('late', 2, false),
      ('early', 1, false),
      ('old', 0, true),
    ]) {
      await firestore
          .collection('programWhatsappCannedReplies')
          .doc('p1_$id')
          .set({
            'programId': 'p1',
            'organizerId': 'o1',
            'cannedReplyId': id,
            'label': id,
            'variants': [
              {'language': 'en', 'text': 'Hello $id'},
            ],
            'sortOrder': order,
            'archived': archived,
            'revision': 1,
          });
    }
    return firestore;
  }

  Object? threadIdOf(Map<Object?, Object?> row) => row['threadId'];

  ProgramInboxViewsRepository repository(FakeFirebaseFirestore firestore) {
    final clock = AppClock.custom(() => now);
    return ProgramInboxViewsRepository(
      firestore,
      ProgramAccessRepository(firestore, clock),
      clock,
    );
  }

  test(
    'the communications and guest relations duties read every thread row',
    () async {
      for (final duty in ['communications', 'guestRelations']) {
        final firestore = await seeded(access(duties: {duty: hour}));
        final rows = await repository(
          firestore,
        ).watchThreadRows('p1', 'u1').first;
        expect(rows.map((row) => row['threadId']).toSet(), {
          'p1_h1',
          'p1_h2',
          'p1_h3',
        }, reason: duty);
      }
    },
  );

  test(
    'another duty is denied, and so is an expired communications duty',
    () async {
      final gone = ms(const Duration(seconds: -1));
      for (final view in [
        access(duties: {'hotelDesk': hour}),
        access(duties: {'functionCheckIn': hour}),
        access(duties: {'communications': gone}, expiresAt: gone),
      ]) {
        final firestore = await seeded(view);
        await expectLater(
          repository(firestore).watchThreadRows('p1', 'u1'),
          emitsError(isA<PermissionException>()),
        );
      }
    },
  );

  group('one person on the staff of two programmes', () {
    // The same guest family writes to both weddings, and u1 holds guest
    // relations in each. Thread ids follow the server's
    // `<programId>_<householdId>` shape.
    Future<FakeFirebaseFirestore> twoPrograms() async {
      final firestore = FakeFirebaseFirestore();
      for (final programId in ['p1', 'p2']) {
        await firestore
            .collection('programAccessViews')
            .doc('${programId}__u1')
            .set(
              access(programId: programId, duties: {'guestRelations': hour}),
            );
        await firestore
            .collection('programWhatsappThreadViews')
            .doc('${programId}_h1')
            .set(
              thread(
                '${programId}_h1',
                programId: programId,
                lastMessageAt: ms(const Duration(minutes: -30)),
              ),
            );
        await firestore
            .collection('programWhatsappMessages')
            .doc('$programId-m1')
            .set(
              message(
                '$programId-m1',
                ms(const Duration(minutes: -40)),
                programId: programId,
                threadId: '${programId}_h1',
              ),
            );
      }
      // A p2 row that names p1's thread: only the program filter keeps it
      // out of p1's conversation.
      await firestore
          .collection('programWhatsappMessages')
          .doc('p2-stray')
          .set(
            message(
              'p2-stray',
              ms(const Duration(minutes: -20)),
              programId: 'p2',
            ),
          );
      return firestore;
    }

    test(
      'the inbox lists only the selected programme, before and after a switch',
      () async {
        final inbox = repository(await twoPrograms());
        for (final programId in ['p1', 'p2', 'p1']) {
          final rows = await inbox.watchThreadRows(programId, 'u1').first;
          expect(rows.map((row) => row['threadId']), [
            '${programId}_h1',
          ], reason: programId);
          expect(rows.map((row) => row['programId']).toSet(), {programId});
        }
      },
    );

    test('a conversation holds only its programme\'s messages', () async {
      final inbox = repository(await twoPrograms());
      for (final programId in ['p1', 'p2']) {
        final opened = await inbox
            .watchThread(programId, '${programId}_h1', 'u1')
            .first;
        expect(opened.programId, programId);
        expect(opened.summary.threadId, '${programId}_h1');
        expect(opened.messages.map((m) => m.messageId), [
          '$programId-m1',
        ], reason: programId);
      }
    });

    test(
      'a thread of the other programme does not open under the selected one',
      () async {
        final inbox = repository(await twoPrograms());
        for (final (programId, threadId) in [
          ('p1', 'p2_h1'),
          ('p2', 'p1_h1'),
        ]) {
          await expectLater(
            inbox.watchThread(programId, threadId, 'u1'),
            emitsError(isA<DocumentNotFoundException>()),
            reason: '$threadId under $programId',
          );
        }
      },
    );

    test(
      'switching programme swaps the rows, and new messages stay in theirs',
      () async {
        final firestore = await twoPrograms();
        final container = ProviderContainer(
          overrides: [
            firebaseFirestoreProvider.overrideWithValue(firestore),
            appClockProvider.overrideWithValue(AppClock.custom(() => now)),
            uidProvider.overrideWith((ref) => Stream.value('u1')),
          ],
        );
        addTearDown(container.dispose);
        container.listen(uidProvider, (_, _) {});
        await container.read(uidProvider.future);

        final p1Rows = programWhatsappThreadRowsStreamProvider('p1');
        final p1Thread = programWhatsappThreadStreamProvider('p1', 'p1_h1');
        final p2Rows = programWhatsappThreadRowsStreamProvider('p2');
        container
          ..listen(p1Rows, (_, _) {})
          ..listen(p1Thread, (_, _) {});
        expect((await container.read(p1Rows.future)).map(threadIdOf), [
          'p1_h1',
        ]);
        expect(
          (await container.read(
            p1Thread.future,
          )).messages.map((m) => m.messageId),
          ['p1-m1'],
        );

        // The planner switches to p2 while p1 stays subscribed.
        container.listen(p2Rows, (_, _) {});
        expect((await container.read(p2Rows.future)).map(threadIdOf), [
          'p2_h1',
        ]);

        // The guest writes to p2 again, on the open thread and a new one.
        await firestore
            .collection('programWhatsappThreadViews')
            .doc('p2_h2')
            .set(
              thread(
                'p2_h2',
                programId: 'p2',
                lastMessageAt: ms(const Duration(minutes: -5)),
                household: 'h2',
              ),
            );
        await firestore
            .collection('programWhatsappMessages')
            .doc('p2-m2')
            .set(
              message(
                'p2-m2',
                ms(const Duration(minutes: -5)),
                programId: 'p2',
                threadId: 'p2_h1',
              ),
            );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(container.read(p2Rows).requireValue.map(threadIdOf), [
          'p2_h2',
          'p2_h1',
        ]);
        expect(container.read(p1Rows).requireValue.map(threadIdOf), ['p1_h1']);
        expect(
          container
              .read(p1Thread)
              .requireValue
              .messages
              .map((m) => m.messageId),
          ['p1-m1'],
        );
      },
    );
  });

  test(
    'a conversation holds its messages oldest first with author names',
    () async {
      final firestore = await seeded(access(role: 'manager'));
      final thread = await repository(
        firestore,
      ).watchThread('p1', 'p1_h1', 'u1').first;
      expect(thread.messages.map((m) => m.messageId), ['m1', 'm2', 'm3']);
      expect(thread.messages[1].authorName, 'Arjun');
      expect(thread.messages[0].authorName, isNull);
      expect(thread.truncated, isFalse);
      expect(thread.household!.label, 'The Mehra family');
      expect(thread.household!.guestCount, 4);
      expect(thread.summary.unreadCount, 1);
      expect(thread.summary.serviceWindowOpen, isTrue);
    },
  );

  test('the 24-hour window is the clock: closed past its instant', () async {
    final firestore = await seeded(access(role: 'manager'));
    final closed = await repository(
      firestore,
    ).watchThread('p1', 'p1_h3', 'u1').first;
    expect(closed.summary.serviceWindowOpen, isFalse);
    expect(closed.household, isNull);
  });

  test('the inbox splits segments and counts them from the rows', () {
    final rows = [
      thread('p1_h1', lastMessageAt: 10),
      thread('p1_h2', state: 'handled', lastMessageAt: 30),
      thread('p1_h3', lastMessageAt: 20),
    ];
    final inbox = programWhatsappInboxFromViews(
      programId: 'p1',
      filter: ProgramWhatsappFilter.needsYou,
      rows: rows,
      sender: null,
      now: now,
    );
    expect(inbox.needsYou, 2);
    expect(inbox.handled, 1);
    expect(inbox.all, 3);
    expect(inbox.threads.map((t) => t.threadId), ['p1_h3', 'p1_h1']);
  });

  test('saved replies list by sort order without the archived ones', () async {
    final firestore = await seeded(access(role: 'manager'));
    final replies = await repository(
      firestore,
    ).watchCannedReplies('p1', 'u1').first;
    expect(replies.map((reply) => reply.cannedReplyId), ['early', 'late']);
  });

  test('a long conversation shows its newest messages and says older ones '
      'are left out', () async {
    final firestore = await seeded(access(role: 'manager'));
    final messages = firestore.collection('programWhatsappMessages');
    Future<ProgramWhatsappThread> open() =>
        repository(firestore).watchThread('p1', 'p1_h1', 'u1').first;
    expect((await open()).truncated, isFalse);
    for (var index = 0; index < programWhatsappThreadMessageWindow; index++) {
      await messages
          .doc('long-$index')
          .set(message('long-$index', ms(Duration(seconds: index - 1000))));
    }
    final thread = await repository(
      firestore,
    ).watchThread('p1', 'p1_h1', 'u1').firstWhere((thread) => thread.truncated);
    expect(thread.messages, hasLength(programWhatsappThreadMessageWindow));
    expect(thread.messages.last.messageId, 'long-199');
  });

  test('a new message arrives with no new subscription', () async {
    final firestore = await seeded(access(role: 'manager'));
    final seen = <int>[];
    final subscription = repository(firestore)
        .watchThread('p1', 'p1_h1', 'u1')
        .listen((t) => seen.add(t.messages.length));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(seen.last, 3);
    await firestore
        .collection('programWhatsappMessages')
        .doc('m4')
        .set(message('m4', ms(const Duration(minutes: -1))));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(seen.last, 4);
    await subscription.cancel();
  });
}
