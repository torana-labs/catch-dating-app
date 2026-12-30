import 'dart:convert';

import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeFunctions extends Fake implements FirebaseFunctions {
  _FakeFunctions(this.reply);

  final Object? reply;
  final calls = <(String, Object?)>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _FakeCallable(this, name);
}

class _FakeCallable extends Fake implements HttpsCallable {
  _FakeCallable(this.functions, this.name);

  final _FakeFunctions functions;
  final String name;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    functions.calls.add((name, parameters));
    return _FakeResult<T>(functions.reply as T);
  }
}

class _FakeResult<T> extends Fake implements HttpsCallableResult<T> {
  _FakeResult(this.data);

  @override
  final T data;
}

/// The nested maps a platform channel hands back, without their key types.
Object? _untyped(Object? value) => switch (value) {
  Map() => <Object?, Object?>{
    for (final entry in value.entries) entry.key: _untyped(entry.value),
  },
  List() => <Object?>[for (final item in value) _untyped(item)],
  _ => value,
};

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(
          repoFile('contracts/fixtures/valid/$name.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

Map<String, dynamic> _record() => _fixture('organizer_public_page_doc');

void main() {
  test('watches the published record, and null while there is none', () async {
    final firestore = FakeFirebaseFirestore();
    final repository = OrganizerPageRepository(
      firestore,
      _FakeFunctions(null),
      const AppClock(),
    );
    expect(await repository.watchPage('next-proof').first, isNull);

    await firestore
        .collection('organizerPublicPage')
        .doc('next-proof')
        .set(_record());
    final page = await repository.watchPage('next-proof').first;
    expect(page?.name, 'Next proof organizer');
  });

  test("a preview reads the server's own page, or null", () async {
    final functions = _FakeFunctions(
      _untyped({
        'preview': {'organizerPage': _record(), 'eventPage': null},
      }),
    );
    final page = await OrganizerPageRepository(
      FakeFirebaseFirestore(),
      functions,
      const AppClock(),
    ).previewPage('next-proof');

    expect(page?.name, 'Next proof organizer');
    expect(page?.upcomingEvents, isNotEmpty);
    expect(functions.calls.single.$1, 'manageOrganizerOwnerPage');
    expect(functions.calls.single.$2, {
      'organizerId': 'next-proof',
      'requestId': 'preview',
      'action': 'preview',
    });

    final none = await OrganizerPageRepository(
      FakeFirebaseFirestore(),
      _FakeFunctions(
        _untyped({
          'preview': {'organizerPage': null, 'eventPage': null},
        }),
      ),
      const AppClock(),
    ).previewPage('next-proof');
    expect(none, isNull);
  });

  test('notes are added, pinned and removed one change at a time', () async {
    final functions = _FakeFunctions(null);
    final repository = OrganizerPageRepository(
      FakeFirebaseFirestore(),
      functions,
      const AppClock(),
    );
    await repository.addNote(
      organizerId: 'next-proof',
      requestId: 'request-1',
      text: 'New courts from March.',
      pinned: true,
    );
    await repository.pinNote(
      organizerId: 'next-proof',
      requestId: 'request-2',
      noteId: 'note-1',
      pinned: false,
    );
    await repository.removeNote(
      organizerId: 'next-proof',
      requestId: 'request-3',
      noteId: 'note-1',
    );

    expect(functions.calls.map((call) => call.$1).toSet(), {
      'manageOrganizerOwnerPage',
    });
    expect(
      [for (final call in functions.calls) call.$2],
      [
        {
          'organizerId': 'next-proof',
          'requestId': 'request-1',
          'action': 'addNote',
          'text': 'New courts from March.',
          'pinned': true,
        },
        {
          'organizerId': 'next-proof',
          'requestId': 'request-2',
          'action': 'pinNote',
          'noteId': 'note-1',
          'pinned': false,
        },
        {
          'organizerId': 'next-proof',
          'requestId': 'request-3',
          'action': 'removeNote',
          'noteId': 'note-1',
        },
      ],
    );
  });

  test("reads an event's page the same two ways", () async {
    final record = _fixture('event_public_page_doc');
    final firestore = FakeFirebaseFirestore();
    final functions = _FakeFunctions(
      _untyped({
        'preview': {'organizerPage': _record(), 'eventPage': record},
      }),
    );
    final repository = OrganizerPageRepository(
      firestore,
      functions,
      const AppClock(),
    );
    expect(await repository.watchEventPage('open-upcoming').first, isNull);
    await firestore
        .collection('eventPublicPage')
        .doc('open-upcoming')
        .set(record);
    final published = await repository.watchEventPage('open-upcoming').first;
    expect(published?.title, 'Sunrise Social 5K');

    final preview = await repository.previewEventPage(
      organizerId: 'next-proof',
      eventId: 'open-upcoming',
    );
    expect(preview?.title, 'Sunrise Social 5K');
    expect(preview?.plan, hasLength(2));
    expect(functions.calls.single.$2, {
      'organizerId': 'next-proof',
      'eventId': 'open-upcoming',
      'requestId': 'preview',
      'action': 'preview',
    });
  });
}
