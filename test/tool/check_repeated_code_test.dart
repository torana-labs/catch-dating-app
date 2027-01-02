import 'package:flutter_test/flutter_test.dart';

import '../../tool/design/check_repeated_code.dart';

void main() {
  String lines(int from, int count) =>
      [for (var i = from; i < from + count; i++) 'call$i();'].join('\n');

  test('a run that stands in two files is found once, by its lines', () {
    expect(
      findRepeatedRuns({
        'b.dart': 'other();\n${lines(0, 12)}\nlast();',
        'a.dart': lines(0, 12),
      }),
      [(lines: 12, first: 'a.dart:1', second: 'b.dart:2')],
    );
    expect(
      findRepeatedRuns({'a.dart': lines(0, 8), 'b.dart': lines(0, 8)}),
      isEmpty,
      reason: 'eight lines are too few',
    );
  });

  test('comments, imports, brackets and indents make no difference', () {
    final plain = lines(0, 9);
    final dressed = plain
        .split('\n')
        .map((line) => '  $line\n  // why\n  }')
        .join('\n');
    expect(
      findRepeatedRuns({
        'a.dart': plain,
        'b.dart': "import 'a.dart'\n    show One,\n        Two;\n\n$dressed",
      }).single,
      (lines: 9, first: 'a.dart:1', second: 'b.dart:5'),
    );
  });

  test('a third copy counts again, and a run never crosses two files', () {
    expect(
      findRepeatedRuns({
        for (final name in ['a', 'b', 'c']) '$name.dart': lines(0, 10),
      }).map((run) => run.lines),
      [10, 10],
    );
    expect(
      findRepeatedRuns({
        'a.dart': lines(0, 10),
        'b.dart': lines(0, 5),
        'c.dart': lines(5, 5),
      }),
      isEmpty,
    );
  });

  test('two runs that touch are two, and no line counts twice', () {
    final runs = findRepeatedRuns({
      'a.dart': lines(0, 10),
      'b.dart': lines(20, 10),
      'c.dart': '${lines(0, 10)}\n${lines(20, 10)}',
    });
    expect(runs, [
      (lines: 10, first: 'a.dart:1', second: 'c.dart:1'),
      (lines: 10, first: 'b.dart:1', second: 'c.dart:11'),
    ]);
  });

  test('an option called part or library is code', () {
    final code = '${lines(0, 4)}\npart: one,\nlibrary: two,\n${lines(4, 3)}';
    expect(findRepeatedRuns({'a.dart': code, 'b.dart': code}).single.lines, 9);
  });

  test('a run whose end first stood elsewhere stays one run', () {
    expect(
      findRepeatedRuns({
        'a.dart': lines(3, 9),
        'b.dart': '${lines(0, 9)}\nother();',
        'c.dart': lines(0, 12),
      }).last,
      (lines: 12, first: 'b.dart:1', second: 'c.dart:1'),
    );
  });

  test('a list of alike lines is no copy of itself', () {
    expect(
      findRepeatedRuns({'a.dart': List.filled(12, 'null,').join('\n')}),
      isEmpty,
    );
  });
}
