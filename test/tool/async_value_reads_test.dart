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
        'composition:ref.watch(watched).value',
        'unheldStream:ref.read(liveNumbers.future)',
        'composition:widgetRead.asData',
        'action:widgetRead.requireValue',
        'action:listenRead.value',
        'action:handlerRead.value',
        'composition:mappedRead.value',
      ]);
    },
  );

  test('only composition reads are refused', () {
    const composed = AsyncValueRead(
      'a.dart',
      1,
      'value',
      ReadKind.composition,
      'x.value',
    );
    const action = AsyncValueRead(
      'a.dart',
      2,
      'asData',
      ReadKind.action,
      'x.asData',
    );

    expect(compositionReads(const [composed, action]), [composed]);
  });
}
