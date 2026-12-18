import 'dart:io';

import 'package:test/test.dart';

import '../../tool/architecture/check_async_value_reads.dart';

void main() {
  const fixture = 'test/tool/fixtures/async_value_reads_fixture.dart';

  test(
    'counts AsyncValue reads by type, not AsyncData, and sorts them by where they '
    'run',
    () async {
      final reads = await scanAsyncValueReads(
        Directory.current.absolute.path,
        onlyPaths: const [fixture],
      );
      final summary = [
        for (final read in reads) '${read.kind.name}:${read.source}',
      ];

      expect(summary, [
        'composition:collapsedRead.value',
        'action:actionRead.value',
        'composition:widgetRead.asData',
        'action:widgetRead.requireValue',
        'action:listenRead.value',
        'action:handlerRead.value',
        'composition:mappedRead.value',
      ]);
    },
  );

  test(
    'the baseline may only shrink, and a smaller count asks for --write',
    () {
      AsyncValueRead read(String path) =>
          AsyncValueRead(path, 1, 'value', ReadKind.composition, 'x.value');
      final reads = [read('a.dart'), read('a.dart'), read('b.dart')];
      final counts = compositionCounts(reads);

      expect(counts, {'a.dart': 2, 'b.dart': 1});
      expect(
        compareWithBaseline(counts, {'a.dart': 2, 'b.dart': 1}, reads),
        isEmpty,
      );

      final grew = compareWithBaseline(counts, {
        'a.dart': 1,
        'b.dart': 1,
      }, reads);
      expect(grew.single, contains('a.dart has 2 composition read(s)'));

      final added = compareWithBaseline(counts, {'a.dart': 2}, reads);
      expect(added.single, contains('b.dart has 1 composition read(s)'));

      final shrank = compareWithBaseline(counts, {
        'a.dart': 3,
        'b.dart': 1,
        'gone.dart': 2,
      }, reads);
      expect(shrank, hasLength(2));
      expect(shrank, everyElement(contains('run --write')));
    },
  );
}
