import 'dart:async';

import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/firebase/reduced_copies.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

FirebaseException _denied() =>
    FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');

const _withoutMoney = 'hostReducedCopies/withoutMoney/guests';
const _namesOnly = 'hostReducedCopies/namesOnly/guests';

void main() {
  Stream<String> watch(
    Stream<String> Function(String path) read,
    List<String> opened,
  ) => watchFullOrReduced(
    collection: 'guests',
    levels: ReducedLevel.values,
    read: (path) {
      opened.add(path);
      return read(path);
    },
    nothingSaved: (value) => value.isEmpty,
  );

  test('reads the full record when the rules allow it', () async {
    final opened = <String>[];
    final stream = watch((path) => Stream.value('from $path'), opened);
    await expectLater(stream, emitsInOrder(['from guests', emitsDone]));
    expect(opened, ['guests']);
  });

  test('a refused reader gets the first copy the rules allow', () async {
    final opened = <String>[];
    final stream = watch(
      (path) =>
          path == _namesOnly ? Stream.value('names') : Stream.error(_denied()),
      opened,
    );
    await expectLater(stream, emitsInOrder(['names', emitsDone]));
    expect(opened, ['guests', _withoutMoney, _namesOnly]);
  });

  test('a refused one-time read gets the copy', () async {
    final value = await fetchFullOrReduced(
      collection: 'guests',
      levels: const [ReducedLevel.namesOnly],
      read: (path) async => path == 'guests' ? throw _denied() : 'from $path',
    );
    expect(value, 'from $_namesOnly');
  });

  test('offline, a copy the device saved is shown until the server answers '
      'for the full record', () async {
    final full = StreamController<String>();
    addTearDown(full.close);
    final seen = <String>[];
    final subscription = watch(
      (path) => switch (path) {
        'guests' => full.stream,
        _withoutMoney => Stream.value(''),
        _ => Stream.value('names'),
      },
      [],
    ).listen(seen.add);
    addTearDown(subscription.cancel);

    full.add('');
    await pumpEventQueue();
    expect(seen, ['names']);

    full.add('full');
    await pumpEventQueue();
    expect(seen, ['names', 'full']);
  });

  test('offline with nothing saved anywhere, the empty answer shows', () async {
    final stream = watch((path) => Stream.value(''), []);
    await expectLater(stream, emits(''));
  });

  test('pages come from the copy, and more pages too', () async {
    final copy = _Pager(
      Stream.value(const LivePages(items: ['Ada'], hasMore: true)),
    );
    final pager = pageFullOrReduced<String>(
      collection: 'guests',
      levels: const [ReducedLevel.namesOnly],
      read: (path) => path == 'guests' ? _Pager(Stream.error(_denied())) : copy,
    );
    final first = await pager.pages.first;
    pager.loadMore();
    expect(first.items, ['Ada']);
    expect(copy.asked, 1);
  });
}

class _Pager implements LivePager<String> {
  _Pager(this.pages);

  @override
  final Stream<LivePages<String>> pages;
  int asked = 0;

  @override
  void loadMore() => asked++;
}
