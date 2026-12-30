// ignore_for_file: subtype_of_sealed_class, a stand-in answers like the rules.
import 'dart:async';

import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/watch_documents.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Json = Map<String, dynamic>;

void main() {
  final refusal = FirebaseException(
    plugin: 'cloud_firestore',
    code: 'permission-denied',
  );
  Stream<List<String>> watch(Map<String, Stream<_Json?>> rows) =>
      watchDocumentsOneByOne(
        ids: [...rows.keys, rows.keys.first],
        collection: _Rows(rows),
        read: (snapshot) => snapshot.data()!['name'] as String?,
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch the rows',
          resource: 'rows',
        ),
      );

  test('a missing or refused record is left out of the list', () async {
    final names = await watch({
      'c': Stream.value({'name': 'Third'}),
      'a': Stream.value({'name': 'First'}),
      'missing': Stream.value(null),
      'refused': Stream.error(refusal),
      'unnamed': Stream.value({'name': null}),
    }).first;
    expect(names, ['First', 'Third']);
  });

  test('a list whose every record is refused is an error', () async {
    await expectLater(
      watch({'a': Stream.error(refusal), 'b': Stream.error(refusal)}),
      emitsError(anything),
    );
  });

  test('any other failure is an error, not a shorter list', () async {
    await expectLater(
      watch({
        'a': Stream.value({'name': 'First'}),
        'b': Stream.error(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ),
      }),
      emitsError(anything),
    );
  });
}

class _Rows extends Fake implements CollectionReference<_Json> {
  _Rows(this.rows);

  final Map<String, Stream<_Json?>> rows;

  @override
  DocumentReference<_Json> doc([String? path]) => _Row(rows[path]!);
}

class _Row extends Fake implements DocumentReference<_Json> {
  _Row(this.data);

  final Stream<_Json?> data;

  @override
  Stream<DocumentSnapshot<_Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => data.map(_Read.new);
}

class _Read extends Fake implements DocumentSnapshot<_Json> {
  _Read(this._data);

  final _Json? _data;

  @override
  bool get exists => _data != null;

  @override
  _Json? data() => _data;
}
