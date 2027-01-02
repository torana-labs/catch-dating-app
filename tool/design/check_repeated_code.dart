import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Counts the lines of app code that already stand somewhere else, against the
/// limits in `tool/design/repeated_code.json`: one job has one piece.
///
/// A run counts from [repeatedRun] lines on. Comments, imports, lines of
/// brackets only, generated files and test support are left out.
///
/// Without `--check` it lists the longest runs; `--list 200` lists more.
void main(List<String> args) {
  final root = Directory.current.path;
  final list = args.contains('--check')
      ? 0
      : int.parse(
          args.contains('--list') ? args[args.indexOf('--list') + 1] : '40',
        );
  final limits =
      (jsonDecode(
                File('$root/tool/design/repeated_code.json').readAsStringSync(),
              )
              as Map<String, Object?>)['most']!
          as Map<String, Object?>;
  final code = {
    'apps': readCode(root, [
      for (final group in ['apps', 'packages'])
        for (final entry in Directory(
          '$root/$group',
        ).listSync().whereType<Directory>())
          '${entry.path}/lib',
    ], RegExp(r'\.dart$')),
    'web': readCode(root, [
      for (final folder in ['website', 'admin', 'packages/web-ui'])
        '$root/$folder/src',
    ], RegExp(r'\.tsx?$')),
  };
  for (final MapEntry(key: id, value: files) in code.entries) {
    final runs = findRepeatedRuns(files);
    final lines = runs.fold(0, (sum, run) => sum + run.lines);
    final most = limits[id]! as int;
    final longest = runs.toList()..sort((a, b) => b.lines.compareTo(a.lines));
    for (final run in longest.take(list)) {
      stdout.writeln(
        '${run.lines} lines  ${run.second}\n  as in  ${run.first}',
      );
    }
    stdout.writeln(switch (lines) {
      final n when n > most =>
        '$id: $n lines stand a second time, and the limit is $most. Move what '
            'two places share into one piece that both use. '
            '`dart run tool/design/check_repeated_code.dart` lists them.',
      final n when n < most =>
        '$id: $n lines stand a second time, and the limit is $most. Lower '
            '`most` in tool/design/repeated_code.json to $n.',
      final n => '$id: $n lines stand a second time, as before.',
    });
    if (lines > most && args.contains('--check')) exitCode = 1;
  }
}

/// How many lines in a row, the same as elsewhere, are no accident.
const repeatedRun = 9;

/// [lines] lines at [second], a file and its line, that stand at [first] too.
typedef RepeatedRun = ({int lines, String first, String second});

typedef _Line = ({String file, int number, String text});

/// The handwritten files with [name] under [folders], by their path from
/// [root].
Map<String, String> readCode(String root, List<String> folders, RegExp name) =>
    {
      for (final folder in folders.map(Directory.new))
        if (folder.existsSync())
          for (final file in folder.listSync(recursive: true).whereType<File>())
            if (name.hasMatch(file.path) && !_leftOut.hasMatch(file.path))
              file.path.substring(root.length + 1): file.readAsStringSync(),
    };

final _leftOut = RegExp(
  r'\.(g|freezed|d|test|stories)\.\w+$'
  '|/(generated|testing|stories|catch_test_support|catch_ui_lints)/',
);

/// The runs in [files] that stand in an earlier place too. Each line counts
/// once, however many copies there are before it.
List<RepeatedRun> findRepeatedRuns(Map<String, String> files) {
  final code = <_Line>[
    for (final path in files.keys.toList()..sort()) ...[
      ..._codeLines(path, files[path]!),
      // No run goes on into the next file.
      (file: path, number: 0, text: '\u0000$path'),
    ],
  ];
  // The first place of each run of [repeatedRun] lines.
  final firsts = <String, int>{};
  final runs = <RepeatedRun>[];
  // The run being followed: where it began, its first place and its end.
  var start = 0;
  var first = -1;
  var end = 0;
  void close() {
    // A few lines more that stand with other ones first are the same run.
    if (end - start case final more && > 0 && < repeatedRun) {
      final run = runs.removeLast();
      runs.add((lines: run.lines + more, first: run.first, second: run.second));
    } else if (end > start) {
      runs.add((
        lines: end - start,
        first: '${code[first].file}:${code[first].number}',
        second: '${code[start].file}:${code[start].number}',
      ));
    }
    start = end;
  }

  for (var i = 0; i + repeatedRun <= code.length; i++) {
    final window = code.getRange(i, i + repeatedRun);
    if (window.any((line) => line.number == 0)) continue;
    final text = window.map((line) => line.text).join('\n');
    final before = firsts.putIfAbsent(text, () => i);
    // A list of alike lines is no copy of the line before.
    if (before + repeatedRun > i) continue;
    if (i > end || before - first != i - start) {
      close();
      start = max(i, end);
      first = before + start - i;
    }
    end = i + repeatedRun;
  }
  close();
  return runs;
}

Iterable<_Line> _codeLines(String path, String source) sync* {
  var inComment = false;
  var inImport = false;
  for (final (i, raw) in const LineSplitter().convert(source).indexed) {
    final text = raw.trim();
    if (inComment || text.startsWith('/*')) {
      inComment = !text.contains('*/');
      continue;
    }
    if (inImport || _import.hasMatch(text)) {
      inImport = !text.endsWith(';');
      continue;
    }
    if (text.startsWith('//') || !_word.hasMatch(text)) continue;
    yield (file: path, number: i + 1, text: text);
  }
}

final _import = RegExp(
  r"""^((import|export)\s+(type\s+)?([*{'"]|\w+(\s+from\b|,))"""
  r"""|part\s+(of\b|['"])|library(\s+[\w.]+)?;)""",
);
final _word = RegExp(r'\w');
