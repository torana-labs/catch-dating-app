import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:catch_ui_lints/source_roots.dart';

import 'flutter_test_reads.dart';
import 'flutter_test_shards.dart';

export 'flutter_test_shards.dart';

part 'flutter_test_inputs.dart';

bool _testFile(String name) => testPackage(name) != null;

const _componentGraph = 'tool/harness/component_graph.json';

const _uiProbeScript = 'tool/check_catch_ui_lints.sh';
const _generatedProbe =
    'packages/catch_ui_lints/probes/catch_ui_lint_probes.dart';

/// Tests of the lint engine depend on its probe APIs, not every screen that
/// uses those APIs. Product diagnostics still run on every selected Flutter CI.
bool needsUiLintSmoke({
  required Map<String, String> before,
  required Map<String, String> after,
  required Set<String> changed,
  bool full = false,
  Set<String> ordinaryDocuments = const {},
}) {
  final sourceChanges = changed.difference(ordinaryDocuments);
  if (full ||
      sourceChanges.isEmpty ||
      sourceChanges.any(
        (name) =>
            !name.endsWith('.dart') ||
            !(name.startsWith('lib/') ||
                isPagesSource(name) ||
                name.startsWith('test/') ||
                isPackageTestFile(name)),
      )) {
    return true;
  }
  try {
    for (final tree in [before, after]) {
      final script = tree[_uiProbeScript];
      if (script == null || !tree.containsKey(_generatedProbe)) return true;
      final corpora = RegExp(
        "<<'DART'\\n([\\s\\S]*?)\\nDART",
        multiLine: true,
      ).allMatches(script).map((match) => match.group(1)!).toList();
      if (corpora.isEmpty) return true;
      final graph = _Imports({...tree});
      final inputs = graph.closure(_generatedProbe);
      for (var index = 0; index < corpora.length; index++) {
        final name = 'tool/ui_probe_$index.dart';
        graph.files[name] = corpora[index];
        inputs.addAll(graph.closure(name));
      }
      if (inputs.any(sourceChanges.contains)) return true;
    }
    return false;
  } on Object {
    return true;
  }
}

/// Only narrows the unit and widget tests the shards run ([testPackage]).
/// Native, Catch UI, kernel, golden, integration, analysis and contract gates
/// retain their independent owners.
///
/// [generatedBefore] and [generatedAfter] hold the untracked Dart the schema
/// contract generator emits at base and head. With both, a contract or
/// generator change selects the importers of the generated files it changes,
/// and generated files' own imports join the graph. Without them, a generator
/// input keeps the full suite and generated Dart is an opaque leaf.
Map<String, Object> selectFlutterTests({
  required Map<String, String> before,
  required Map<String, String> after,
  required Set<String> changed,
  bool full = false,
  Set<String> ordinaryDocuments = const {},
  Map<String, String>? generatedBefore,
  Map<String, String>? generatedAfter,
  Set<String>? beforePaths,
  Set<String>? afterPaths,
}) {
  // Every tracked path at each commit, against which declared reads resolve.
  beforePaths ??= before.keys.toSet();
  afterPaths ??= after.keys.toSet();
  final generated = generatedBefore != null && generatedAfter != null;
  if (generated) {
    final names = {...generatedBefore.keys, ...generatedAfter.keys};
    if (names.any((name) => !_untrackedGeneratedDart(name))) {
      throw ArgumentError('Generated contract outputs must be untracked Dart');
    }
    before = {...before, ...generatedBefore};
    after = {...after, ...generatedAfter};
  }
  final all = after.keys.where(_testFile).toList()..sort();
  if (all.isEmpty) throw StateError('No shard Flutter tests exist.');
  Map<String, Object> result(List<String> files, String reason) => {
    'mode': files.length == all.length ? 'full' : 'affected',
    'reason': reason,
    'totalTests': all.length,
    'selectedTests': files.length,
    'files': files,
  };
  final sourceChanges = changed.difference(ordinaryDocuments);
  if (full || sourceChanges.isEmpty) {
    return result(all, 'Full validation or no usable change window');
  }
  final generatedChanges = <String>{
    if (generated)
      for (final name in {...generatedBefore.keys, ...generatedAfter.keys})
        if (generatedBefore[name] != generatedAfter[name]) name,
  };
  // Package resolution, toolchain, generated localizations, runner
  // configuration and bundled assets reach every test without an import.
  final global =
      sourceChanges
          .where(
            (name) =>
                (!generated && _generatedContractInput(name)) ||
                _globalTestInput(name) ||
                _possiblyBundled(name, before) ||
                _possiblyBundled(name, after),
          )
          .toList()
        ..sort();
  if (global.isNotEmpty) {
    return result(
      all,
      'Toolchain, package, localization, runner or bundled asset input changed: ${global.join(', ')}',
    );
  }
  try {
    final oldGraph = _Imports(
      before,
      opaqueGenerated: !generated,
      paths: beforePaths,
    );
    final newGraph = _Imports(
      after,
      opaqueGenerated: !generated,
      paths: afterPaths,
    );
    final selected = <String>[];
    final coveredChanges = <String>{
      // Removed test files cannot execute at head. Their deletion does not
      // establish coverage for any changed production source.
      for (final name in sourceChanges)
        if (_testFile(name) &&
            before.containsKey(name) &&
            !after.containsKey(name))
          name,
      // Outside the root package and its bundle, a test can only read these
      // from disk. Every such reader is a retained filesystem probe or a test
      // whose bounded reads select it below.
      ...sourceChanges.where(_probeOnlyInput),
    };
    for (final test in all) {
      final current = newGraph.testClosure(test);
      final previous = before.containsKey(test)
          ? oldGraph.testClosure(test)
          : <String>{};
      // A dart:io file with bounded reads selects the tests that reach it
      // only when a changed path is one it can read.
      final package = testPackage(test)!;
      final reads = {
        ...newGraph.reads(current, package),
        ...oldGraph.reads(previous, package),
      };
      final impactedChanges = {
        ...{
          ...current,
          ...previous,
        }.intersection({...sourceChanges, ...generatedChanges}),
        ...sourceChanges.where((name) => readsPath(reads, name)),
      };
      coveredChanges.addAll(impactedChanges);
      final impacted = !before.containsKey(test) || impactedChanges.isNotEmpty;
      if (impacted ||
          current.contains(_Imports.fileSystemProbe) ||
          previous.contains(_Imports.fileSystemProbe) ||
          newGraph.readsElsewhere(current, package) ||
          oldGraph.readsElsewhere(previous, package)) {
        selected.add(test);
      }
    }
    // An untested source or an unsupported relationship must not turn the
    // required test gate into a green no-op.
    final uncovered = {
      ...sourceChanges,
      ...generatedChanges,
    }.difference(coveredChanges).toList()..sort();
    if (uncovered.isNotEmpty || selected.isEmpty) {
      return result(
        all,
        'No impacted test could be proven for: ${uncovered.join(', ')}; full fallback',
      );
    }
    return result(
      selected,
      'Union of base/head transitive imports, exports, parts, test configs and bounded file reads; filesystem probes retained'
      '${generatedChanges.isEmpty ? '' : '; ${generatedChanges.length} generated contract outputs changed'}',
    );
  } on Object catch (error) {
    return result(all, 'Conservative fallback: $error');
  }
}

/// The tests [selectFlutterTests] keeps on every change because their file
/// reads cannot be bounded, by repository path, with why: `probe` (the import
/// closure reaches a filesystem probe) or `reads_elsewhere` (a reader's
/// relative reads were bounded for another package's working directory).
/// Descriptive only: selection never consults it. Generated contract Dart is
/// an opaque leaf here, as it is when the generated outputs are not rendered.
Map<String, String> retainedProbes({
  required Map<String, String> files,
  Set<String>? paths,
}) {
  final graph = _Imports(files, paths: paths ?? files.keys.toSet());
  final tests = files.keys.where(_testFile).toList()..sort();
  return {
    for (final test in tests)
      if (graph.testClosure(test) case final closure
          when closure.contains(_Imports.fileSystemProbe) ||
              graph.readsElsewhere(closure, testPackage(test)!))
        test: closure.contains(_Imports.fileSystemProbe)
            ? 'probe'
            : 'reads_elsewhere',
  };
}

class _Imports {
  _Imports(this.files, {this.opaqueGenerated = true, Set<String>? paths})
    : paths = paths ?? files.keys.toSet() {
    for (final entry in files.entries) {
      if (entry.key != 'pubspec.yaml' && !entry.key.endsWith('/pubspec.yaml')) {
        continue;
      }
      final name = RegExp(
        r'^name:\s*([a-zA-Z_][a-zA-Z_0-9]*)\s*$',
        multiLine: true,
      ).firstMatch(entry.value)?.group(1);
      if (name == null) {
        throw StateError('Unsupported package declaration: ${entry.key}');
      }
      final root = entry.key.substring(
        0,
        entry.key.length - 'pubspec.yaml'.length,
      );
      if (packages.containsKey(name)) {
        throw StateError('Ambiguous package: $name');
      }
      packages[name] = '${root}lib/';
    }
  }
  static const fileSystemProbe = '@filesystem-probe';
  final Map<String, String> files;

  /// Whether an import of absent generated contract Dart is a leaf. When the
  /// generated sources are in [files], an absent one is a missing module.
  final bool opaqueGenerated;
  final packages = <String, String>{};
  final edges = <String, Set<String>>{};

  /// Every tracked path, against which declared reads must resolve.
  final Set<String> paths;

  /// The bounded reads of each file-reading file reached so far, as
  /// repository paths.
  final readsOf = <String, Set<String>>{};

  /// The working directory of the test run whose file reads each of
  /// [readsOf] was bounded for: its package directory ([readsPackage]), or
  /// [anyReadsPackage] when it reads only repository paths.
  final readsPackageOf = <String, String>{};

  /// The paths the file-reading files in [closure] can read when
  /// [package]'s tests run them.
  Set<String> reads(Set<String> closure, String package) => {
    for (final name in closure)
      if (_readsFrom(name, package)) ...?readsOf[name],
  };

  /// Whether a file-reading file in [closure] had its relative reads bounded
  /// for another package's working directory, so [package]'s tests would
  /// read other paths: such a test is a filesystem probe.
  bool readsElsewhere(Set<String> closure, String package) => closure.any(
    (name) => readsOf.containsKey(name) && !_readsFrom(name, package),
  );

  bool _readsFrom(String name, String package) =>
      readsPackageOf[name] == package ||
      readsPackageOf[name] == anyReadsPackage;

  Set<String> closure(String start) {
    final visited = <String>{};
    void walk(String name) {
      if (!visited.add(name) || name == fileSystemProbe) return;
      for (final dependency in edges.putIfAbsent(name, () => imports(name))) {
        walk(dependency);
      }
    }

    walk(start);
    return visited;
  }

  /// `flutter test` wraps a test in a `flutter_test_config.dart` from its
  /// directory or an ancestor up to its package directory. Every such config
  /// counts as an import.
  Set<String> testClosure(String test) {
    final result = closure(test);
    final package = testPackage(test);
    final root = package == null || package == '.' ? '' : '$package/';
    var directory = test;
    while (directory.length > root.length && directory.contains('/')) {
      directory = directory.substring(0, directory.lastIndexOf('/'));
      final config = '$directory/flutter_test_config.dart';
      if (files.containsKey(config)) result.addAll(closure(config));
    }
    if (root.isEmpty && files.containsKey('flutter_test_config.dart')) {
      result.addAll(closure('flutter_test_config.dart'));
    }
    return result;
  }

  Set<String> imports(String name) {
    final source = files[name];
    if (source == null) throw StateError('Missing local Dart module: $name');
    final parsed = parseString(
      content: source,
      path: name,
      throwIfDiagnostics: false,
    );
    if (parsed.errors.isNotEmpty) {
      throw StateError('Cannot parse Dart module: $name');
    }
    final dependencies = <String>{};
    // Whether the file can read files: through dart:io, or by repository
    // path through repoFile and repoDirectory.
    var readsFiles = false;
    void add(StringLiteral literal) {
      final value = literal.stringValue;
      if (value == null) throw StateError('Nonliteral Dart URI in $name');
      final uri = Uri.parse(value);
      if (uri.scheme == 'dart') {
        if (value == 'dart:io') readsFiles = true;
        return;
      }
      String target;
      if (uri.scheme == 'package') {
        final split = uri.path.indexOf('/');
        if (split < 1) throw StateError('Invalid package URI: $value');
        final package = uri.path.substring(0, split);
        final root = packages[package];
        if (root == null) {
          return; // External packages are bounded by the lockfile.
        }
        target = '$root${uri.path.substring(split + 1)}';
      } else if (uri.scheme.isEmpty && !uri.hasAbsolutePath) {
        target = Uri(path: name).resolveUri(uri).normalizePath().path;
      } else {
        throw StateError('Unsupported Dart URI: $value');
      }
      if (target == _catchUiExportList && !files.containsKey(target)) {
        dependencies.addAll(files.keys.where(_catchUiLibrary));
        return;
      }
      if (!files.containsKey(target)) {
        if (_untrackedGeneratedL10n(target)) return;
        if (opaqueGenerated && _untrackedGeneratedDart(target)) return;
        throw StateError('Missing local Dart module: $target');
      }
      if (target == repoFileLibrary) readsFiles = true;
      dependencies.add(target);
    }

    for (final directive in parsed.unit.directives) {
      if (directive is UriBasedDirective) {
        add(directive.uri);
        if (directive is NamespaceDirective) {
          for (final conditional in directive.configurations) {
            add(conditional.uri);
          }
        }
      }
    }
    final package = readsPackage(name);
    if (readsFiles && package != null && name != repoFileLibrary) {
      // Relative paths resolve against the test run's working directory, its
      // package directory; a shared helper's working directory is unknown.
      final bounded = fileReads(
        name: name,
        source: source,
        unit: parsed.unit,
        paths: paths,
        workingDirectory: switch (package) {
          '.' => '',
          anyReadsPackage => null,
          _ => package,
        },
      );
      if (bounded == null) {
        dependencies.add(fileSystemProbe);
      } else {
        readsOf[name] = bounded.paths;
        // Repository-path reads are the same from every package directory.
        readsPackageOf[name] = bounded.relative ? package : anyReadsPackage;
      }
    }
    return dependencies;
  }
}

ProcessResult _git(List<String> arguments) {
  final result = Process.runSync(
    'git',
    arguments,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  if (result.exitCode != 0) {
    throw StateError('git ${arguments.first} failed: ${result.stderr}');
  }
  return result;
}

Future<Map<String, String>> _tree(
  String sha, {
  Set<String> includePaths = const {},
}) async {
  final listing = (_git(['ls-tree', '-rz', sha]).stdout as String)
      .split('\u0000')
      .where((entry) => entry.isNotEmpty);
  final entries = <(String, String)>[];
  for (final entry in listing) {
    final split = entry.indexOf('\t');
    final name = entry.substring(split + 1);
    if (!includePaths.contains(name) &&
        name != _componentGraph &&
        name != _uiProbeScript &&
        !name.endsWith('.dart') &&
        name != 'pubspec.yaml' &&
        !name.endsWith('/pubspec.yaml')) {
      continue;
    }
    final header = entry.substring(0, split).split(' ');
    if (header[1] != 'blob' || !['100644', '100755'].contains(header[0])) {
      throw StateError('Unsupported Git entry: $name');
    }
    entries.add((name, header[2]));
  }
  final process = await Process.start('git', ['cat-file', '--batch']);
  final bytesFuture = process.stdout.fold<List<int>>(
    [],
    (bytes, chunk) => bytes..addAll(chunk),
  );
  final errorsFuture = process.stderr.transform(utf8.decoder).join();
  process.stdin.write('${entries.map((entry) => entry.$2).join('\n')}\n');
  await process.stdin.close();
  final bytes = await bytesFuture;
  final errors = await errorsFuture;
  if (await process.exitCode != 0) {
    throw StateError('Cannot read committed sources: $errors');
  }
  var offset = 0;
  final result = <String, String>{};
  for (final (name, object) in entries) {
    final end = bytes.indexOf(10, offset);
    final header = utf8.decode(bytes.sublist(offset, end)).split(' ');
    if (header[0] != object || header[1] != 'blob') {
      throw StateError('Invalid Git object: $name');
    }
    final size = int.parse(header[2]);
    result[name] = utf8.decode(bytes.sublist(end + 1, end + 1 + size));
    offset = end + size + 2;
  }
  return result;
}

// Graphs and manifests come from the same exact Git snapshots as the Dart
// dependency graph. No caller-supplied path ignore list crosses the CLI boundary.
Future<Set<String>> _ordinaryDocuments(
  Map<String, String> before,
  Map<String, String> after,
  Set<String> changed,
) async {
  try {
    final helper = File.fromUri(
      Platform.script.resolve('flutter_document_selection.mjs'),
    ).path;
    final candidates = changed.where((name) => name.endsWith('.md')).toList();
    if (candidates.isEmpty) return {};
    final input = jsonEncode({
      'beforeGraph': jsonDecode(before[_componentGraph]!),
      'afterGraph': jsonDecode(after[_componentGraph]!),
      'changed': candidates,
      'manifests': [
        for (final tree in [before, after])
          {
            for (final entry in tree.entries)
              if (entry.key == 'pubspec.yaml' ||
                  entry.key.endsWith('/pubspec.yaml'))
                entry.key: entry.value,
          },
      ],
    });
    final process = await Process.start('node', [helper]);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(input);
    await process.stdin.close();
    final text = await output;
    await errors;
    if (await process.exitCode != 0) return {};
    final parsed = (jsonDecode(text) as List).cast<String>().toSet();
    return parsed.every(candidates.contains) ? parsed : {};
  } on Object {
    return {}; // Missing Node, graph or unsupported ownership keeps full tests.
  }
}

/// The generated contract Dart at [base] and [head], or null when it cannot be
/// rendered (no Node, no generator dependencies, a differing lockfile).
Future<({Map<String, String> before, Map<String, String> after})?>
_generatedContractOutputs(String base, String head) async {
  try {
    final helper = File.fromUri(
      Platform.script.resolve('flutter_contract_outputs.mjs'),
    ).path;
    final process = await Process.start('node', [
      helper,
      '--base',
      base,
      '--head',
      head,
    ]);
    await process.stdin.close();
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    final text = await output;
    final message = await errors;
    if (await process.exitCode != 0) {
      stderr.writeln('Generated contract outputs unavailable: $message');
      return null;
    }
    final parsed = jsonDecode(text) as Map<String, dynamic>;
    Map<String, String> tree(String key) =>
        (parsed[key] as Map<String, dynamic>).cast<String, String>();
    return (before: tree('before'), after: tree('after'));
  } on Object catch (error) {
    stderr.writeln('Generated contract outputs unavailable: $error');
    return null;
  }
}

Future<void> main(List<String> arguments) async {
  final args = <String, String>{};
  for (var i = 0; i < arguments.length; i += 2) {
    if (i + 1 >= arguments.length ||
        !arguments[i].startsWith('--') ||
        args.containsKey(arguments[i])) {
      throw ArgumentError('Expected unique --name value pairs');
    }
    args[arguments[i]] = arguments[i + 1];
  }
  if (args.keys.any(
    (key) => ![
      '--base',
      '--head',
      '--full',
      '--commit-window',
      '--output',
      '--github-output',
      '--probes-only',
    ].contains(key),
  )) {
    throw ArgumentError('Unknown option');
  }
  if (!['true', 'false'].contains(args['--probes-only'] ?? 'false')) {
    throw ArgumentError('Invalid --probes-only');
  }
  // Reports the always-run set at one commit and selects nothing: no plan,
  // shards or GitHub output are written.
  if (args['--probes-only'] == 'true') {
    final head = args['--head'] ?? '';
    if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(head)) {
      throw ArgumentError('Exact Git SHAs required');
    }
    _git(['cat-file', '-e', '$head^{commit}']);
    final output = args['--output'];
    if (output == null) throw ArgumentError('--output is required');
    final paths =
        (_git(['ls-tree', '-r', '--name-only', '-z', head]).stdout as String)
            .split('\u0000')
            .where((name) => name.isNotEmpty)
            .toSet();
    final probes = retainedProbes(files: await _tree(head), paths: paths);
    File(output).parent.createSync(recursive: true);
    File(output).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({
        'sourceSha': head,
        'probesRetained': [
          for (final entry in probes.entries) {'test': entry.key, 'why': entry.value},
        ],
      })}\n',
    );
    stdout.writeln(
      jsonEncode({'sourceSha': head, 'probesRetained': probes.length}),
    );
    return;
  }
  final base = args['--base'] ?? '';
  final head = args['--head'] ?? '';
  for (final sha in [base, head]) {
    if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(sha)) {
      throw ArgumentError('Exact Git SHAs required');
    }
    _git(['cat-file', '-e', '$sha^{commit}']);
  }
  _git(['merge-base', '--is-ancestor', base, head]);
  if (!['true', 'false'].contains(args['--full'] ?? 'false')) {
    throw ArgumentError('Invalid --full');
  }
  if (!['true', 'false'].contains(args['--commit-window'] ?? 'false')) {
    throw ArgumentError('Invalid --commit-window');
  }
  final commitWindow = args['--commit-window'] == 'true';
  final changed =
      (_git(
                commitWindow
                    ? [
                        'log',
                        '--format=',
                        '--name-only',
                        '--no-renames',
                        '-m',
                        '-z',
                        '$base..$head',
                        '--',
                      ]
                    : ['diff', '--name-only', '--no-renames', '-z', base, head],
              ).stdout
              as String)
          .split('\u0000')
          .where((name) => name.isNotEmpty)
          .toSet();
  final documents = changed.where((name) => name.endsWith('.md')).toSet();
  final before = await _tree(base, includePaths: documents);
  final after = await _tree(head, includePaths: documents);
  Set<String> listing(String sha) =>
      (_git(['ls-tree', '-r', '--name-only', '-z', sha]).stdout as String)
          .split('\u0000')
          .where((name) => name.isNotEmpty)
          .toSet();
  final ordinaryDocuments = await _ordinaryDocuments(before, after, changed);
  // A commit window can change and restore a contract between its endpoints,
  // which endpoint renders cannot see, so such a window keeps the full suite.
  final generatedOutputs =
      args['--full'] == 'true' ||
          (commitWindow && changed.any(_generatedContractInput))
      ? null
      : await _generatedContractOutputs(base, head);
  final plan = selectFlutterTests(
    before: before,
    after: after,
    beforePaths: listing(base),
    afterPaths: listing(head),
    changed: changed,
    full: args['--full'] == 'true',
    ordinaryDocuments: ordinaryDocuments,
    generatedBefore: generatedOutputs?.before,
    generatedAfter: generatedOutputs?.after,
  );
  plan['generatedContractOutputs'] = generatedOutputs != null;
  plan['uiLintSmoke'] = needsUiLintSmoke(
    before: before,
    after: after,
    changed: changed,
    full: args['--full'] == 'true',
    ordinaryDocuments: ordinaryDocuments,
  );
  plan['ordinaryDocuments'] = ordinaryDocuments.toList()..sort();
  plan['commitWindow'] = commitWindow;
  final files = plan['files']! as List<String>;
  final shards = planShards(files);
  final count = shards.length;
  plan['selectedByPackage'] = packageCounts(files);
  final output = args['--output'];
  if (output == null) throw ArgumentError('--output is required');
  File(output).parent.createSync(recursive: true);
  File(output).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({...plan, 'baseSha': base, 'sourceSha': head, 'shards': shards})}\n',
  );
  final githubOutput = args['--github-output'];
  if (githubOutput != null) {
    final matrix = {
      'include': shards
          .map((shard) => Map.from(shard)..remove('files'))
          .toList(),
    };
    File(githubOutput).writeAsStringSync(
      'matrix=${jsonEncode(matrix)}\nshard_total=$count\nui_lint_smoke=${plan['uiLintSmoke']}\n',
      mode: FileMode.append,
    );
  }
  stdout.writeln(jsonEncode({...plan}..remove('files')));
}
