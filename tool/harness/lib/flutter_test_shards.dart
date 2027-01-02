import 'dart:math' as math;

/// Packages whose suites run elsewhere: the package-tests job in
/// `.github/workflows/flutter-ci.yml` runs Catch UI's and the kernel's, and the
/// lint plugin has its own probes.
const _ownJobPackages = {
  'packages/catch_ui',
  'packages/catch_ui_lints',
  'packages/kernel',
};

final _testFolder = RegExp(r'^(?:((?:apps|packages)/[^/]+)/)?test/(.*)$');

/// The directory of the package whose `flutter test` runs [name], or null
/// when the test shards do not run it.
///
/// The shards run the unit and widget tests of the root package (`.`) and of
/// every app and package (`apps/<app>`, `packages/<package>`) but
/// [_ownJobPackages]. Golden suites belong to the macOS goldens lane and
/// `test/integration/` to the app-shell journeys, so neither is a shard test.
String? testPackage(String name) {
  if (!name.endsWith('_test.dart')) return null;
  final match = _testFolder.firstMatch(name);
  if (match == null || _ownJobPackages.contains(match[1])) return null;
  final inTest = match[2]!;
  return inTest.startsWith('goldens/') || inTest.startsWith('integration/')
      ? null
      : match[1] ?? '.';
}

/// Whether [name] is under the test folder of a package the shards run, other
/// than an app or the root.
bool isPackageTestFile(String name) {
  final package = _testFolder.firstMatch(name)?[1];
  return package != null &&
      package.startsWith('packages/') &&
      !_ownJobPackages.contains(package);
}

/// The package directory whose test runs a test-side file's relative reads
/// resolve against, or null for a file whose reads are not test reads: root
/// `test/` and `tool/` files belong to the root package, an app's or package's
/// `test/` files to it, and the shared test-support package's `lib/` files to
/// whichever package's test runs them ([anyReadsPackage]).
String? readsPackage(String name) {
  if (name.startsWith('tool/')) return '.';
  if (name.startsWith(testSupportLib)) return anyReadsPackage;
  final match = _testFolder.firstMatch(name);
  if (match == null || _ownJobPackages.contains(match[1])) return null;
  return match[1] ?? '.';
}

/// [readsPackage] of a file that every package's tests may run, so it has no
/// one working directory: only its repository-path reads can be bounded.
const anyReadsPackage = '*';

/// The shared test-support package's library folder.
const testSupportLib = 'packages/catch_test_support/lib/';

/// The library whose `repoFile` and `repoDirectory` read files by repository
/// path. The selector reads their arguments in other files; the library
/// itself only walks up from the working directory to the root pubspec, a
/// global input.
const repoFileLibrary = '${testSupportLib}repo_file.dart';

/// How many of the shard tests [files] each package directory runs.
Map<String, int> packageCounts(List<String> files) {
  final counts = <String, int>{};
  for (final file in files) {
    counts.update(testPackage(file)!, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts;
}

/// [name], a shard test, relative to the directory its `flutter test` runs in.
String packageRelative(String name) {
  final package = testPackage(name);
  if (package == null) throw ArgumentError('Not a shard test: $name');
  return package == '.' ? name : name.substring(package.length + 1);
}

/// A package group's fixed cost, counted in test files. Every group is its own
/// `flutter test` run and pays a cold compile before its first test. Measured
/// on hosted runners: about 35 s a run plus 2.4 s a file, so 15 files.
const filesPerGroup = 15;

/// The work one shard takes, in test files: 110 files of one package. That
/// keeps the test step near five minutes; each shard also pays about 85 s of
/// setup and its own runner-queue wait, so smaller shards would mostly wait.
const shardWork = 110 + filesPerGroup;

/// The most shards a run may use. Seven hold the full suite's slowest shard
/// near ten minutes; with five it took 11 to 14 of the 15 its job was allowed.
const maxShards = 7;

/// How many shards [files] run in: one per [shardWork], at least one when any
/// test is selected, at most [maxShards].
int shardCount(List<String> files) => files.isEmpty
    ? 0
    : math.min(maxShards, (_work(files) + shardWork - 1) ~/ shardWork);

int _work(List<String> files) =>
    files.length + filesPerGroup * packageCounts(files).length;

/// The shard matrix for the selected [files], each shard's files grouped by
/// the package directory its `flutter test` runs in.
///
/// Packages go in largest first, each to the shard with the least work. One
/// that overfills it is split, never into a group smaller than the compile it
/// adds, so shards end within a small group's work of each other.
List<Map<String, Object>> planShards(List<String> files) {
  final count = shardCount(files);
  if (count == 0) return [];
  final shards = [for (var index = 0; index < count; index++) <String>[]];
  final work = List.filled(count, 0);
  final target = (_work(files) + count - 1) ~/ count;
  final packages = <String, List<String>>{};
  for (final file in [...files]..sort()) {
    packages.putIfAbsent(testPackage(file)!, () => []).add(file);
  }
  final largestFirst = packages.keys.toList()
    ..sort((a, b) {
      final bySize = packages[b]!.length.compareTo(packages[a]!.length);
      return bySize != 0 ? bySize : a.compareTo(b);
    });
  for (final package in largestFirst) {
    var left = packages[package]!;
    while (left.isNotEmpty) {
      var lightest = 0;
      for (var index = 1; index < count; index++) {
        if (work[index] < work[lightest]) lightest = index;
      }
      final room = target - work[lightest] - filesPerGroup;
      final split =
          room >= filesPerGroup && left.length - room >= filesPerGroup;
      final taken = split ? left.sublist(0, room) : left;
      shards[lightest].addAll(taken);
      work[lightest] += taken.length + filesPerGroup;
      left = left.sublist(taken.length);
    }
  }
  return [
    for (var index = 0; index < count; index++)
      {
        'shard_index': index,
        'shard_label': index + 1,
        'shard_total': count,
        'files': shards[index]..sort(),
        'groups': [
          for (final package in {
            for (final file in shards[index]) testPackage(file)!,
          })
            {
              'package': package,
              'files': [
                for (final file in shards[index])
                  if (testPackage(file) == package) packageRelative(file),
              ],
            },
        ],
      },
  ];
}
