import 'dart:convert';
import 'dart:io';

import 'package:catch_ui_lints/source_roots.dart';
import 'package:test/test.dart';

import 'flutter_test_selection.dart';

const fixture = {
  'pubspec.yaml': 'name: example\n',
  'lib/a.dart': 'const a = 1;',
  'lib/b.dart': "export 'a.dart';",
  'lib/c.dart': 'const c = 1;',
  'test/a_test.dart': "import 'package:example/b.dart'; void main() {}",
  'test/c_test.dart': "import '../lib/c.dart'; void main() {}",
};
List<String> selected(Map<String, Object> plan) =>
    plan['files']! as List<String>;
Map<String, Object> plan(
  Set<String> changed, {
  Map<String, String>? before,
  Map<String, String>? after,
  bool full = false,
  Set<String> ordinaryDocuments = const {},
}) => selectFlutterTests(
  before: before ?? fixture,
  after: after ?? fixture,
  changed: changed,
  full: full,
  ordinaryDocuments: ordinaryDocuments,
);

void main() {
  test('shards follow the work, between one and the most allowed', () {
    List<String> tests(int count, [String package = '']) => [
      for (var i = 0; i < count; i++) '${package}test/t${i}_test.dart',
    ];
    expect(shardCount([]), 0);
    expect(shardCount(tests(1)), 1);
    expect(shardCount(tests(110)), 1);
    expect(shardCount(tests(111)), 2);
    // Every package group adds a compile, so few files can need two shards.
    expect(
      shardCount([for (var i = 0; i < 9; i++) ...tests(1, 'packages/p$i/')]),
      2,
    );
    expect(shardCount(tests(900)), maxShards);
  });
  test('shard tests are the unit and widget tests of every package', () {
    expect(testPackage('test/a_test.dart'), '.');
    expect(testPackage('apps/host/test/today/today_test.dart'), 'apps/host');
    expect(
      testPackage('packages/platform/test/cache/a_test.dart'),
      'packages/platform',
    );
    expect(packageRelative('apps/host/test/a_test.dart'), 'test/a_test.dart');
    expect(packageRelative('test/a_test.dart'), 'test/a_test.dart');
    for (final other in [
      'test/goldens/home_test.dart',
      'test/integration/shell_test.dart',
      'apps/host/test/goldens/home_test.dart',
      'apps/host/test/integration/journey_test.dart',
      'apps/host/integration_test/journey_test.dart',
      'apps/host/test/support/pump.dart',
      'packages/catch_ui/test/button_test.dart',
      'packages/kernel/test/labelled_test.dart',
      'packages/platform/test/goldens/home_test.dart',
      'widgetbook/test/inventory_test.dart',
    ]) {
      expect(testPackage(other), isNull, reason: other);
    }
  });
  test('shards balance files and compiles, and run every file once', () {
    final files = [
      for (var i = 0; i < 300; i++)
        'apps/host/test/h${'$i'.padLeft(3, '0')}_test.dart',
      for (var i = 0; i < 100; i++) 'packages/pages/test/p${i}_test.dart',
      for (var i = 0; i < 40; i++) 'test/tool/t${i}_test.dart',
      for (var package = 0; package < 12; package++)
        for (var i = 0; i < 5; i++) 'packages/p$package/test/t${i}_test.dart',
    ]..shuffle();
    final shards = planShards(files);
    expect(
      [for (final shard in shards) shard['shard_label']],
      [1, 2, 3, 4, 5, 6],
    );
    final run = [
      for (final shard in shards)
        for (final group in shard['groups']! as List<Map<String, Object>>)
          for (final file in group['files']! as List<String>)
            group['package'] == '.' ? file : '${group['package']}/$file',
    ];
    expect(run.toSet(), files.toSet());
    expect(run, hasLength(files.length));
    final work = [
      for (final shard in shards)
        (shard['files']! as List).length +
            filesPerGroup * (shard['groups']! as List).length,
    ]..sort();
    expect(work.last - work.first, lessThanOrEqualTo(2 * filesPerGroup));
    // A small package is one flutter test run, never two.
    expect(
      [
        for (final shard in shards)
          for (final group in shard['groups']! as List<Map<String, Object>>)
            group['package'],
      ].where((package) => package == 'packages/p0'),
      hasLength(1),
    );
    expect(planShards(files..shuffle()), shards);
    expect(packageCounts(['test/a_test.dart', 'apps/host/test/b_test.dart']), {
      '.': 1,
      'apps/host': 1,
    });
    expect(planShards([]), isEmpty);
  });
  test('CLI binds document ownership and full fallback to committed trees', () {
    final root = Directory.systemTemp.createTempSync(
      'catch-flutter-selection-',
    );
    final selector = File(
      'tool/harness/lib/flutter_test_selection.dart',
    ).absolute.path;
    final packages = File('.dart_tool/package_config.json').absolute.path;
    String git(List<String> args) {
      final result = Process.runSync('git', args, workingDirectory: root.path);
      expect(result.exitCode, 0, reason: result.stderr as String);
      return (result.stdout as String).trim();
    }

    void write(String name, String text) {
      final file = File('${root.path}/$name');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }

    String commit() {
      git(['add', '.']);
      git([
        '-c',
        'user.name=CI test',
        '-c',
        'user.email=ci@example.invalid',
        'commit',
        '--quiet',
        '-m',
        'fixture',
      ]);
      return git(['rev-parse', 'HEAD']);
    }

    try {
      git(['init', '--quiet']);
      for (final entry in fixture.entries) {
        write(entry.key, entry.value);
      }
      write(
        'test/probe_test.dart',
        "import 'dart:io'; void main() => File(Platform.environment['P']!);",
      );
      write('docs/feature.md', 'Before');
      write(
        'tool/harness/component_graph.json',
        File('tool/harness/component_graph.json').readAsStringSync(),
      );
      write('.gitignore', 'plan.json\nbin/\n');
      final base = commit();
      write('lib/a.dart', 'const a = 2;');
      write('docs/feature.md', 'After');
      final head = commit();
      Map<String, dynamic> run({
        bool full = false,
        String? path,
        bool commitWindow = false,
        String? selectedBase,
        String? selectedHead,
      }) {
        final result = Process.runSync(
          Platform.resolvedExecutable,
          [
            '--packages=$packages',
            selector,
            '--base',
            selectedBase ?? base,
            '--head',
            selectedHead ?? head,
            '--full',
            '$full',
            '--commit-window',
            '$commitWindow',
            '--output',
            '${root.path}/plan.json',
          ],
          workingDirectory: root.path,
          environment: path == null ? null : {'PATH': path},
        );
        expect(result.exitCode, 0, reason: result.stderr as String);
        return jsonDecode(File('${root.path}/plan.json').readAsStringSync())
            as Map<String, dynamic>;
      }

      final selected = run();
      expect(selected['baseSha'], base);
      expect(selected['sourceSha'], head);
      expect(selected['mode'], 'affected');
      expect(selected['files'], ['test/a_test.dart', 'test/probe_test.dart']);
      expect(selected['ordinaryDocuments'], ['docs/feature.md']);
      expect(run(full: true)['selectedTests'], 3);
      // Prose is probe-only without the Node classifier. A missing classifier
      // runtime only loses the ordinary-document list; it never fails open.
      final bin = Directory('${root.path}/bin')..createSync();
      final gitPath = (Process.runSync('which', ['git']).stdout as String)
          .trim();
      Link('${bin.path}/git').createSync(gitPath);
      final withoutNode = run(path: bin.path);
      expect(withoutNode['ordinaryDocuments'], isEmpty);
      expect(withoutNode['files'], selected['files']);
      // An intermediate dependency edge is absent from both initial snapshots.
      // Its changed owner remains in the committed window, selecting the head
      // test that a finalized predecessor-based selector would require.
      write('lib/b.dart', "export 'c.dart';");
      final intermediate = commit();
      write('lib/b.dart', "export 'a.dart';");
      write('lib/c.dart', 'const c = 2;');
      final restored = commit();
      final endpoint = run(selectedBase: head, selectedHead: restored);
      expect(endpoint['files'], ['test/c_test.dart', 'test/probe_test.dart']);
      final window = run(
        selectedBase: head,
        selectedHead: restored,
        commitWindow: true,
      );
      expect(window['reason'], startsWith('Union of base/head'));
      expect(window['commitWindow'], true);
      expect(window['files'], [
        'test/a_test.dart',
        'test/c_test.dart',
        'test/probe_test.dart',
      ]);
      final finalized = run(selectedBase: intermediate, selectedHead: restored);
      expect(
        (window['files'] as List).toSet().containsAll(
          finalized['files'] as List,
        ),
        isTrue,
      );
      // A removed/renamed dependency also survives the window and never loses
      // the dependent test when the original name is restored.
      git(['mv', 'lib/a.dart', 'lib/renamed.dart']);
      write('lib/b.dart', "export 'renamed.dart';");
      commit();
      git(['mv', 'lib/renamed.dart', 'lib/a.dart']);
      write('lib/b.dart', "export 'a.dart';");
      final renamedBack = commit();
      final renamedWindow = run(
        selectedBase: restored,
        selectedHead: renamedBack,
        commitWindow: true,
      );
      expect((renamedWindow['files'] as List), contains('test/a_test.dart'));
      // Committed manifests decide bundling: an asset under a probe-only
      // directory still reaches every test without an import.
      write(
        'pubspec.yaml',
        'name: example\nflutter:\n  assets:\n    - design/brand/\n',
      );
      write('design/brand/logo.svg', '<svg/>');
      final declared = commit();
      write('design/brand/logo.svg', '<svg></svg>');
      final bundled = commit();
      final asset = run(selectedBase: declared, selectedHead: bundled);
      expect(asset['mode'], 'full');
      expect(asset['reason'], contains('design/brand/logo.svg'));
      write('design/screens.json', '{}');
      final unbundled = commit();
      expect(run(selectedBase: bundled, selectedHead: unbundled)['files'], [
        'test/probe_test.dart',
      ]);
      // Each shard groups its files by the package directory they run from.
      write('apps/host/pubspec.yaml', 'name: catch_host_app\n');
      write(
        'apps/host/test/host_test.dart',
        "import 'package:example/a.dart'; void main() {}",
      );
      final withApp = commit();
      write('lib/a.dart', 'const a = 3;');
      final appChange = commit();
      final app = run(selectedBase: withApp, selectedHead: appChange);
      expect(app['files'], [
        'apps/host/test/host_test.dart',
        'test/a_test.dart',
        'test/probe_test.dart',
      ]);
      expect(app['selectedByPackage'], {'apps/host': 1, '.': 2});
      expect(app['shards'], [
        {
          'shard_index': 0,
          'shard_label': 1,
          'shard_total': 1,
          'files': app['files'],
          'groups': [
            {
              'package': 'apps/host',
              'files': ['test/host_test.dart'],
            },
            {
              'package': '.',
              'files': ['test/a_test.dart', 'test/probe_test.dart'],
            },
          ],
        },
      ]);
    } finally {
      root.deleteSync(recursive: true);
    }
  });
  test('lint engine probes follow their API dependencies and fail closed', () {
    final tree = {
      ...fixture,
      'tool/check_catch_ui_lints.sh':
          "run_probe <<'DART'\nimport 'package:example/b.dart';\nDART\n",
      'packages/catch_ui_lints/probes/catch_ui_lint_probes.dart':
          'const probe = 1;',
    };
    bool needs(Set<String> changed) =>
        needsUiLintSmoke(before: tree, after: tree, changed: changed);
    expect(needs({'lib/c.dart'}), false);
    expect(
      needsUiLintSmoke(
        before: tree,
        after: tree,
        changed: {'lib/c.dart', 'docs/feature.md'},
        ordinaryDocuments: {'docs/feature.md'},
      ),
      false,
    );
    expect(
      needsUiLintSmoke(
        before: tree,
        after: tree,
        changed: {'lib/a.dart', 'docs/feature.md'},
        ordinaryDocuments: {'docs/feature.md'},
      ),
      true,
    );

    expect(needs({'test/c_test.dart'}), false);
    expect(needs({'packages/platform/test/c_test.dart'}), false);
    expect(needs({'packages/catch_ui/test/c_test.dart'}), true);
    expect(needs({'lib/a.dart'}), true);
    expect(needs({'pubspec.lock'}), true);
    expect(needs({'packages/catch_ui_lints/lib/plugin.dart'}), true);
    expect(
      needsUiLintSmoke(before: {}, after: tree, changed: {'lib/c.dart'}),
      true,
    );
    expect(
      needsUiLintSmoke(
        before: tree,
        after: tree,
        changed: {'lib/c.dart'},
        full: true,
      ),
      true,
    );
  });
  test('ordinary prose does not broaden a proven source change', () {
    expect(
      selected(
        plan(
          {'lib/a.dart', 'docs/feature.md'},
          ordinaryDocuments: {'docs/feature.md'},
        ),
      ),
      ['test/a_test.dart'],
    );
    // Prose outside the bundle is probe-only even without the classifier.
    expect(selected(plan({'lib/a.dart', 'docs/feature.md'})), [
      'test/a_test.dart',
    ]);
    expect(
      plan({'docs/feature.md'}, ordinaryDocuments: {'docs/feature.md'})['mode'],
      'full',
    );
    expect(
      plan(
        {'lib/a.dart', 'docs/feature.md'},
        ordinaryDocuments: {'docs/feature.md'},
        full: true,
      )['mode'],
      'full',
    );
    final files = {
      ...fixture,
      'test/probe_test.dart':
          "import 'dart:io'; void main() => File(Platform.environment['P']!);",
    };
    expect(
      selected(
        plan(
          {'lib/a.dart', 'docs/feature.md'},
          before: files,
          after: files,
          ordinaryDocuments: {'docs/feature.md'},
        ),
      ),
      ['test/a_test.dart', 'test/probe_test.dart'],
    );
  });
  test('transitive exports select dependent tests only', () {
    expect(selected(plan({'lib/a.dart'})), ['test/a_test.dart']);
  });
  test('the catch_ui stub reaches every library behind its export list', () {
    // The list is untracked: tool/design/generate_catch_ui_barrel.mjs writes it.
    final files = {
      ...fixture,
      'packages/catch_ui/pubspec.yaml': 'name: catch_ui\n',
      'packages/catch_ui/lib/catch_ui.dart':
          "library;\nexport 'src/generated/catch_ui_exports.dart';",
      'packages/catch_ui/lib/src/components/catch_row.dart': 'const r = 1;',
      'packages/catch_ui/lib/src/components/catch_internal.dart':
          '// catch_ui: internal\nconst i = 1;',
      'test/row_test.dart':
          "import 'package:catch_ui/catch_ui.dart'; void main() {}",
    };
    for (final changed in [
      'packages/catch_ui/lib/src/components/catch_row.dart',
      'packages/catch_ui/lib/src/components/catch_internal.dart',
    ]) {
      final result = plan({changed}, before: files, after: files);
      expect(result['mode'], 'affected', reason: changed);
      expect(selected(result), ['test/row_test.dart'], reason: changed);
    }
    // A new library joins the list, so its first commit selects the stub's
    // importers too.
    final added = {
      ...files,
      'packages/catch_ui/lib/src/components/catch_new.dart': 'const n = 1;',
    };
    final result = plan(
      {'packages/catch_ui/lib/src/components/catch_new.dart'},
      before: files,
      after: added,
    );
    expect(result['mode'], 'affected');
    expect(selected(result), ['test/row_test.dart']);
  });
  test('changed tests and imported test helpers are selected', () {
    expect(selected(plan({'test/c_test.dart'})), ['test/c_test.dart']);
    final files = {
      ...fixture,
      'test/helper.dart': 'const x = 1;',
      'test/a_test.dart': "import 'helper.dart'; void main() {}",
    };
    expect(selected(plan({'test/helper.dart'}, before: files, after: files)), [
      'test/a_test.dart',
    ]);
  });
  test('old dependency edges survive deletion and rename', () {
    final after = {...fixture}..remove('lib/a.dart');
    after['lib/b.dart'] = 'const b = 1;';
    expect(selected(plan({'lib/a.dart', 'lib/b.dart'}, after: after)), [
      'test/a_test.dart',
    ]);
  });
  test(
    'new tests and removed old tests are handled without an empty shard',
    () {
      final after = {...fixture, 'test/new_test.dart': 'void main() {}'}
        ..remove('test/c_test.dart');
      expect(
        selected(
          plan({'test/new_test.dart', 'test/c_test.dart'}, after: after),
        ),
        ['test/new_test.dart'],
      );
    },
  );
  test('each changed source needs impact proof, including mixed changes', () {
    for (final operation in ['addition', 'edit', 'deletion', 'rename']) {
      final before = {...fixture};
      final after = {...fixture};
      final changed = {'lib/a.dart'};
      if (operation != 'addition') {
        before['lib/uncovered.dart'] = 'const uncovered = 1;';
      }
      if (operation != 'deletion' && operation != 'rename') {
        after['lib/uncovered.dart'] = 'const uncovered = 2;';
      }
      changed.add('lib/uncovered.dart');
      if (operation == 'rename') {
        after['lib/renamed.dart'] = 'const uncovered = 1;';
        changed.add('lib/renamed.dart');
      }
      final result = plan(changed, before: before, after: after);
      expect(result['mode'], 'full', reason: operation);
      expect(result['reason'], contains('lib/uncovered.dart'));
    }
  });
  test('covered source rename retains narrow base and head closure', () {
    final after = {...fixture}..remove('lib/a.dart');
    after['lib/renamed.dart'] = 'const a = 2;';
    after['lib/b.dart'] = "export 'renamed.dart';";
    expect(
      selected(
        plan({'lib/a.dart', 'lib/renamed.dart', 'lib/b.dart'}, after: after),
      ),
      ['test/a_test.dart'],
    );
  });
  test('filesystem probes do not cover unrelated changed source', () {
    final before = {
      ...fixture,
      'test/probe_test.dart':
          "import 'dart:io'; void main() => File(Platform.environment['P']!);",
    };
    final after = {...before, 'lib/uncovered.dart': 'const value = 1;'};
    expect(
      plan(
        {'lib/a.dart', 'lib/uncovered.dart'},
        before: before,
        after: after,
      )['mode'],
      'full',
    );
  });
  test('conditional imports and part directives propagate impact', () {
    final files = {
      ...fixture,
      'lib/b.dart':
          "import 'a.dart' if (dart.library.io) 'conditional.dart'; part 'fragment.dart';",
      'lib/conditional.dart': 'const value = 1;',
      'lib/fragment.dart': "part of 'b.dart'; const fragment = 1;",
    };
    for (final changed in ['lib/conditional.dart', 'lib/fragment.dart']) {
      expect(selected(plan({changed}, before: files, after: files)), [
        'test/a_test.dart',
      ]);
    }
  });
  test('filesystem source probes always run', () {
    final files = {
      ...fixture,
      'test/probe_test.dart':
          "import 'dart:io'; void main() => File(Platform.environment['P']!);",
    };
    expect(selected(plan({'lib/c.dart'}, before: files, after: files)), [
      'test/c_test.dart',
      'test/probe_test.dart',
    ]);
    expect(
      plan(
        {'lib/untested.dart'},
        before: files,
        after: {...files, 'lib/untested.dart': 'const x = 1;'},
      )['mode'],
      'full',
      reason: 'Filesystem probes must not disguise an unproven dependency.',
    );
  });
  test('cycles terminate and imports in comments do not create edges', () {
    final files = {
      ...fixture,
      'lib/a.dart': "import 'b.dart'; // import 'c.dart';\nconst a = 1;",
    };
    expect(selected(plan({'lib/c.dart'}, before: files, after: files)), [
      'test/c_test.dart',
    ]);
  });
  test('external packages are opaque until dependencies change', () {
    final files = {
      ...fixture,
      'lib/a.dart': "import 'package:external/external.dart'; const a = 1;",
    };
    expect(selected(plan({'lib/a.dart'}, before: files, after: files)), [
      'test/a_test.dart',
    ]);
    expect(plan({'pubspec.lock'}, before: files, after: files)['mode'], 'full');
  });
  // A filesystem probe makes every non-full result below narrower than the
  // suite, so a missing rule shows up as an affected plan instead of full.
  final probed = {
    ...fixture,
    'test/support/reader.dart':
        "import 'dart:io'; final reader = File(Platform.environment['P']!);",
    'test/probe_test.dart': "import 'support/reader.dart'; void main() {}",
  };
  Map<String, Object> probedPlan(
    Set<String> changed, {
    Map<String, String> extra = const {},
  }) => plan(
    changed,
    before: {...probed, ...extra},
    after: {...probed, ...extra},
  );
  test('toolchain, package, localization and runner inputs keep full', () {
    for (final input in [
      'pubspec.yaml',
      'pubspec.lock',
      'pubspec_overrides.yaml',
      'apps/consumer/pubspec.yaml',
      'widgetbook/pubspec.yaml',
      'analysis_options.yaml',
      'tool/widget_dedupe/analysis_options.yaml',
      'dart_test.yaml',
      'build.yaml',
      'packages/l10n/l10n.yaml',
      'contracts/firestore/events.schema.json',
      'tool/contracts/generate_schema_contracts.mjs',
      '.metadata',
      'packages/l10n/lib/app_en.arb',
      'tool/ci/toolchain.env',
      '.github/workflows/flutter-ci.yml',
      '.github/actions/setup-flutter/action.yml',
      '.github/actions/load-toolchain/action.yml',
    ]) {
      for (final changed in [
        {input},
        {input, 'lib/a.dart'},
      ]) {
        final result = probedPlan(changed);
        expect(result['mode'], 'full', reason: input);
        expect(result['reason'], contains(input), reason: input);
      }
    }
  });
  test('assets any manifest may bundle keep full, even when probe-only', () {
    final manifests = {
      'pubspec.yaml':
          'name: example\n'
          'flutter:\n'
          '  assets:\n'
          '    - design/brand/\n'
          '    - path: docs/legal/terms.md\n'
          '  fonts:\n'
          '    - family: Brand # docs/comment/ is not a declaration\n'
          '      fonts:\n'
          '        - asset: tool/fonts/brand.ttf\n'
          'flutter_launcher_icons:\n'
          '  image_path: website/public/icon.png\n',
      'packages/ui/pubspec.yaml':
          'name: ui\nflutter:\n  assets: [../../functions/seed.json]\n',
    };
    for (final asset in [
      'design/brand/logo.png',
      'design/brand/nested/mark.svg',
      'docs/legal/terms.md',
      'tool/fonts/brand.ttf',
      'functions/seed.json',
    ]) {
      final result = probedPlan({asset, 'lib/a.dart'}, extra: manifests);
      expect(result['mode'], 'full', reason: asset);
      expect(result['reason'], contains(asset), reason: asset);
    }
    // Undeclared neighbours, comments and non-Flutter sections stay narrow.
    for (final input in [
      'design/brandmark.png',
      'docs/comment/readme.md',
      'website/public/icon.png',
      'functions/seed.ts',
    ]) {
      expect(selected(probedPlan({input, 'lib/a.dart'}, extra: manifests)), [
        'test/a_test.dart',
        'test/probe_test.dart',
      ], reason: input);
    }
    // Ancestor, alias and escaped declarations make the manifest opaque.
    for (final opaque in [
      {'pubspec.yaml': 'name: example\nflutter:\n  assets:\n    - ./\n'},
      {'packages/ui/pubspec.yaml': 'name: ui\nflutter:\n  assets: [../../]\n'},
      {
        'pubspec.yaml':
            'name: example\ndirs: &dirs [docs/]\nflutter:\n  assets: *dirs\n',
      },
      {'pubspec.yaml': 'name: example\nflutter:\n  assets: ["docs\\x2f"]\n'},
      {'pubspec.yaml': 'name: example\nflutter:\n  assets: [/abs/]\n'},
    ]) {
      expect(
        probedPlan({'docs/feature.md', 'lib/a.dart'}, extra: opaque)['mode'],
        'full',
        reason: '$opaque',
      );
    }
    // A declaration that leaves the repository cannot bundle a tracked file.
    expect(
      selected(
        probedPlan(
          {'docs/feature.md'},
          extra: {'pubspec.yaml': 'name: example\nflutter:\n  assets: [../]\n'},
        ),
      ),
      ['test/probe_test.dart'],
    );
  });
  test('probe-only inputs select the filesystem probes that can read them', () {
    final external = {
      'design/screens/catch.screens.json',
      'design/visual_baselines/admin/home.png',
      'functions/src/index.ts',
      'website/src/app/page.tsx',
      'admin/src/App.tsx',
      'operations/src/run.ts',
      'artifacts/marketing/hero.png',
      'docs/plans/spec.md',
      'apps/host/lib/people/inbox/README.md',
      'tool/design/check.mjs',
      'tool/unimported.dart',
      '.github/workflows/ci.yml',
      'test/goldens/home.png',
      'test/goldens/home_golden_test.dart',
      'packages/catch_ui/test/goldens/baseline/root_family.light.png',
      'packages/catch_ui/test/goldens/root_family_test.dart',
      'packages/catch_ui/test/primitives/catch_button_test.dart',
      'packages/catch_ui/test/flutter_test_config.dart',
      'packages/catch_ui/test/fixtures/sample.json',
      'packages/kernel/test/labelled_test.dart',
      'widgetbook/lib/main.dart',
      'apps/host/ios/Runner/Info.plist',
      'firestore.rules',
      'package-lock.json',
      'infra/firebase/terraform.tfvars',
      'fastlane/Fastfile',
      'Gemfile.lock',
      'packages/brand/brand.json',
      'packages/web-config/generated/catch-tokens.css',
      'packages/web-ui/src/components/CatchBadge.module.css',
    };
    expect(selected(probedPlan({...external, 'lib/a.dart'})), [
      'test/a_test.dart',
      'test/probe_test.dart',
    ]);
    for (final input in external) {
      final result = probedPlan({input});
      expect(result['mode'], 'affected', reason: input);
      expect(selected(result), ['test/probe_test.dart'], reason: input);
    }
    // With no test able to read the disk, nothing proves coverage.
    expect(plan({'design/screens/catch.screens.json'})['mode'], 'full');
  });
  test(
    'untracked generated Dart is a leaf the import graph can pass through',
    () {
      final files = {
        ...probed,
        'packages/platform/pubspec.yaml': 'name: catch_platform\n',
        'lib/uses_generated.dart':
            "import 'package:catch_platform/schema_contracts/generated/paths.g.dart'; const usesGenerated = 1;",
        'test/g_test.dart':
            "import '../lib/uses_generated.dart'; void main() {}",
      };
      expect(
        selected(
          plan({'lib/uses_generated.dart'}, before: files, after: files),
        ),
        ['test/g_test.dart', 'test/probe_test.dart'],
      );
    },
  );
  test(
    'untracked generated localizations are a leaf with or without rendered contracts',
    () {
      final files = {
        ...probed,
        'packages/l10n/pubspec.yaml': 'name: catch_l10n\n',
        'lib/uses_l10n.dart':
            "import 'package:catch_l10n/generated/app_localizations.dart'; const usesL10n = 1;",
        'test/l_test.dart': "import '../lib/uses_l10n.dart'; void main() {}",
      };
      for (final rendered in [null, const <String, String>{}]) {
        final result = selectFlutterTests(
          before: files,
          after: files,
          changed: {'lib/uses_l10n.dart'},
          generatedBefore: rendered,
          generatedAfter: rendered,
        );
        expect(selected(result), ['test/l_test.dart', 'test/probe_test.dart']);
      }
    },
  );
  test('a root test importing a package-owned test helper still needs it', () {
    final files = {
      ...probed,
      'packages/catch_ui/pubspec.yaml': 'name: catch_ui\n',
      'packages/catch_ui/test/support/pump.dart': 'const pump = 1;',
      'test/uses_pump_test.dart':
          "import '../packages/catch_ui/test/support/pump.dart'; void main() {}",
    };
    expect(
      selected(
        plan(
          {'packages/catch_ui/test/support/pump.dart'},
          before: files,
          after: files,
        ),
      ),
      ['test/probe_test.dart', 'test/uses_pump_test.dart'],
    );
  });
  group('rendered contract outputs', () {
    const generatedDir = 'packages/platform/lib/schema_contracts/generated';
    final files = {
      ...probed,
      'packages/platform/pubspec.yaml': 'name: catch_platform\n',
      'lib/uses_generated.dart':
          "import 'package:catch_platform/schema_contracts/generated/paths.g.dart'; const usesGenerated = 1;",
      'test/g_test.dart': "import '../lib/uses_generated.dart'; void main() {}",
    };
    const rendered = {
      '$generatedDir/paths.g.dart':
          "import 'package:example/c.dart'; const paths = 1;",
      '$generatedDir/unused.g.dart': 'const unused = 1;',
      'packages/catch_events/lib/data/generated/request.g.dart': 'const r = 1;',
    };
    Map<String, Object> rendersPlan(
      Set<String> changed, {
      Map<String, String> after = const {},
    }) => selectFlutterTests(
      before: files,
      after: files,
      changed: changed,
      generatedBefore: rendered,
      generatedAfter: {...rendered, ...after},
    );

    test('an input with unchanged outputs selects only filesystem probes', () {
      for (final input in [
        'contracts/bigquery/events.schema.json',
        'contracts/functions/runtime_modules.json',
        'contracts/callables/create_event.schema.json',
        'tool/contracts/generate_schema_contracts.mjs',
        'tool/contracts/schema_spec_order.json',
      ]) {
        final result = rendersPlan({input});
        expect(result['mode'], 'affected', reason: input);
        expect(selected(result), ['test/probe_test.dart'], reason: input);
      }
    });
    test('a changed output selects its importers', () {
      final result = rendersPlan(
        {'contracts/firestore/events.schema.json'},
        after: {'$generatedDir/paths.g.dart': 'const paths = 2;'},
      );
      expect(selected(result), ['test/g_test.dart', 'test/probe_test.dart']);
      expect(result['reason'], contains('1 generated contract outputs'));
    });
    test('an added, removed or unimported output needs proof', () {
      for (final after in [
        {'$generatedDir/unused.g.dart': 'const unused = 2;'},
        {'$generatedDir/added.g.dart': 'const added = 1;'},
      ]) {
        final result = rendersPlan({'contracts/catalogs/x.json'}, after: after);
        expect(result['mode'], 'full', reason: '$after');
        expect(result['reason'], contains(after.keys.single));
      }
      final removed = selectFlutterTests(
        before: files,
        after: files,
        changed: {'contracts/catalogs/x.json'},
        generatedBefore: rendered,
        generatedAfter: {...rendered}..remove('$generatedDir/unused.g.dart'),
      );
      expect(removed['mode'], 'full');
      expect(removed['reason'], contains('unused.g.dart'));
    });
    test('generated imports of tracked sources join the graph', () {
      expect(selected(rendersPlan({'lib/c.dart'})), [
        'test/c_test.dart',
        'test/g_test.dart',
        'test/probe_test.dart',
      ]);
      // Without the rendered outputs the generated module is opaque.
      expect(selected(plan({'lib/c.dart'}, before: files, after: files)), [
        'test/c_test.dart',
        'test/probe_test.dart',
      ]);
    });
    test('an import of an output the generator did not emit fails closed', () {
      final result = selectFlutterTests(
        before: files,
        after: files,
        changed: {'lib/c.dart'},
        generatedBefore: const {},
        generatedAfter: const {},
      );
      expect(result['mode'], 'full');
      expect(result['reason'], contains('paths.g.dart'));
    });
    test('only untracked generated Dart may be rendered', () {
      expect(
        () => selectFlutterTests(
          before: files,
          after: files,
          changed: {'lib/c.dart'},
          generatedBefore: const {'lib/c.dart': 'const c = 3;'},
          generatedAfter: const {'lib/c.dart': 'const c = 3;'},
        ),
        throwsArgumentError,
      );
    });
    test('a promoted context package\'s generated Dart may be rendered', () {
      final promoted = '${contextPackageRoots.first}data/generated/r.g.dart';
      expect(
        () => selectFlutterTests(
          before: files,
          after: files,
          changed: {'contracts/c.json'},
          generatedBefore: {promoted: 'const r = 1;'},
          generatedAfter: {promoted: 'const r = 2;'},
        ),
        returnsNormally,
      );
    });
  });
  group('bounded file reads', () {
    final files = {
      ...probed,
      'test/support/schemas.dart':
          '// test-selection-reads: design/\n'
          "import 'dart:io'; File schema(String s) => File('design/\$s');",
      'test/schema_test.dart': "import 'support/schemas.dart'; void main() {}",
      'test/support/fixture.dart':
          "import 'dart:io'; final x = File('test/fixtures/x.json');",
      'test/fixture_test.dart': "import 'support/fixture.dart'; void main() {}",
    };
    final paths = {
      ...files.keys,
      'design/screens/a.json',
      'test/fixtures/x.json',
      'test/fixtures/y.json',
    };
    Map<String, Object> boundedPlan(Set<String> changed) => selectFlutterTests(
      before: files,
      after: files,
      beforePaths: paths,
      afterPaths: paths,
      changed: changed,
    );

    test('a change under a declared root selects the tests that read it', () {
      expect(selected(boundedPlan({'design/screens/a.json'})), [
        'test/probe_test.dart',
        'test/schema_test.dart',
      ]);
    });
    test('a change outside the reads leaves bounded readers out', () {
      expect(selected(boundedPlan({'lib/a.dart'})), [
        'test/a_test.dart',
        'test/probe_test.dart',
      ]);
    });
    test('a fixture its literal reader reads no longer needs the suite', () {
      final result = boundedPlan({'test/fixtures/x.json'});
      expect(result['mode'], 'affected');
      expect(selected(result), [
        'test/fixture_test.dart',
        'test/probe_test.dart',
      ]);
      // A fixture nothing is known to read still keeps the full suite.
      expect(boundedPlan({'test/fixtures/y.json'})['mode'], 'full');
    });
    test('a declaration whose root is not in the tree keeps a probe', () {
      final plan = selectFlutterTests(
        before: files,
        after: files,
        beforePaths: files.keys.toSet(),
        afterPaths: files.keys.toSet(),
        changed: {'lib/a.dart'},
      );
      expect(selected(plan), contains('test/schema_test.dart'));
      expect(selected(plan), isNot(contains('test/fixture_test.dart')));
    });
  });
  group('app packages', () {
    final files = {
      ...probed,
      'apps/host/pubspec.yaml': 'name: catch_host_app\n',
      'apps/host/lib/today.dart':
          "import 'package:example/a.dart'; const today = a;",
      'apps/host/lib/unused.dart': 'const unused = 1;',
      'apps/host/test/today_test.dart':
          "import 'package:catch_host_app/today.dart'; void main() {}",
      'apps/host/test/support/fixture.dart':
          "import 'dart:io'; final x = File('test/fixtures/x.json');",
      'apps/host/test/fixture_test.dart':
          "import 'support/fixture.dart'; void main() {}",
      'apps/host/test/flutter_test_config.dart': 'void testExecutable() {}',
      'flutter_test_config.dart': 'void testExecutable() {}',
    };
    final paths = {...files.keys, 'apps/host/test/fixtures/x.json'};
    Map<String, Object> appPlan(
      Set<String> changed, {
      Map<String, String> extra = const {},
    }) => selectFlutterTests(
      before: {...files, ...extra},
      after: {...files, ...extra},
      beforePaths: {...paths, ...extra.keys},
      afterPaths: {...paths, ...extra.keys},
      changed: changed,
    );

    test('app tests join the plan through the import graph', () {
      expect(appPlan({'apps/host/lib/today.dart'})['totalTests'], 5);
      expect(selected(appPlan({'apps/host/lib/today.dart'})), [
        'apps/host/test/today_test.dart',
        'test/probe_test.dart',
      ]);
      expect(selected(appPlan({'lib/a.dart'})), [
        'apps/host/test/today_test.dart',
        'test/a_test.dart',
        'test/probe_test.dart',
      ]);
      // App sources are not probe-only: an untested one needs proof.
      expect(appPlan({'apps/host/lib/unused.dart'})['mode'], 'full');
    });
    test('native folders, journeys and goldens stay probe-only', () {
      for (final input in [
        'apps/host/ios/Runner/Info.plist',
        'apps/host/web/index.html',
        'apps/consumer/integration_test/app_shell_smoke_test.dart',
        'apps/host/integration_test/host_app_shell_journeys_test.dart',
        'apps/host/test/integration/host_app_shell_journeys_test.dart',
        'apps/host/test/goldens/baseline/home.png',
        'apps/host/test/goldens/home_golden_test.dart',
      ]) {
        final result = appPlan({input});
        expect(result['mode'], 'affected', reason: input);
        expect(selected(result), ['test/probe_test.dart'], reason: input);
      }
    });
    test('relative reads resolve against the app package directory', () {
      final result = appPlan({'apps/host/test/fixtures/x.json'});
      expect(result['mode'], 'affected');
      expect(selected(result), [
        'apps/host/test/fixture_test.dart',
        'test/probe_test.dart',
      ]);
      // A root test running the same reader reads other paths: a probe.
      final cross = appPlan(
        {'lib/c.dart'},
        extra: {
          'test/cross_test.dart':
              "import '../apps/host/test/support/fixture.dart'; void main() {}",
        },
      );
      expect(selected(cross), [
        'test/c_test.dart',
        'test/cross_test.dart',
        'test/probe_test.dart',
      ]);
    });
    test(
      'retained probes name the always-run set, and selection keeps exactly it',
      () {
        final extra = {
          'test/cross_test.dart':
              "import '../apps/host/test/support/fixture.dart'; void main() {}",
        };
        final probes = retainedProbes(
          files: {...files, ...extra},
          paths: {...paths, ...extra.keys},
        );
        expect(probes, {
          'test/cross_test.dart': 'reads_elsewhere',
          'test/probe_test.dart': 'probe',
        });
        // A change no test imports or reads selects exactly the retained probes:
        // the descriptive set matches what selection keeps.
        expect(
          selected(appPlan({'apps/host/ios/Runner/Info.plist'}, extra: extra)),
          probes.keys.toList(),
        );
        // Bounded readers in their own package are not retained.
        expect(probes, isNot(contains('apps/host/test/fixture_test.dart')));
      },
    );
    test('test configs stop at the app package directory', () {
      expect(selected(appPlan({'apps/host/test/flutter_test_config.dart'})), [
        'apps/host/test/fixture_test.dart',
        'apps/host/test/today_test.dart',
        'test/probe_test.dart',
      ]);
      expect(selected(appPlan({'flutter_test_config.dart'})), [
        'test/a_test.dart',
        'test/c_test.dart',
        'test/probe_test.dart',
      ]);
    });
  });
  test('--probes-only reports the always-run set and writes no plan', () {
    final root = Directory.systemTemp.createTempSync('catch-flutter-probes-');
    final selector = File(
      'tool/harness/lib/flutter_test_selection.dart',
    ).absolute.path;
    final packages = File('.dart_tool/package_config.json').absolute.path;
    String git(List<String> args) {
      final result = Process.runSync('git', args, workingDirectory: root.path);
      expect(result.exitCode, 0, reason: result.stderr as String);
      return (result.stdout as String).trim();
    }

    try {
      git(['init', '--quiet']);
      final files = {
        ...fixture,
        'test/probe_test.dart':
            "import 'dart:io'; void main() => File(Platform.environment['P']!);",
      };
      for (final entry in files.entries) {
        File('${root.path}/${entry.key}')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(entry.value);
      }
      git(['add', '.']);
      git([
        '-c',
        'user.name=CI test',
        '-c',
        'user.email=ci@example.invalid',
        'commit',
        '--quiet',
        '-m',
        'fixture',
      ]);
      final head = git(['rev-parse', 'HEAD']);
      final output = '${root.path}/out/probes.json';
      final run = Process.runSync(Platform.resolvedExecutable, [
        '--packages=$packages',
        selector,
        '--probes-only',
        'true',
        '--head',
        head,
        '--output',
        output,
      ], workingDirectory: root.path);
      expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
      expect(jsonDecode(File(output).readAsStringSync()), {
        'sourceSha': head,
        'probesRetained': [
          {'test': 'test/probe_test.dart', 'why': 'probe'},
        ],
      });
      expect(jsonDecode(run.stdout as String), {
        'sourceSha': head,
        'probesRetained': 1,
      });
      final invalid = Process.runSync(Platform.resolvedExecutable, [
        '--packages=$packages',
        selector,
        '--probes-only',
        'yes',
        '--head',
        head,
        '--output',
        output,
      ], workingDirectory: root.path);
      expect(invalid.exitCode, isNot(0));
    } finally {
      root.deleteSync(recursive: true);
    }
  });
  test('Dart sources outside lib and test are covered by the import graph', () {
    final files = {
      ...probed,
      'tool/helper.dart': 'const helper = 1;',
      'packages/ui/pubspec.yaml': 'name: ui\n',
      'packages/ui/lib/widget.dart': 'const widget = 1;',
      'packages/ui/lib/unused.dart': 'const unused = 1;',
      'test/c_test.dart':
          "import '../tool/helper.dart'; import '../lib/c.dart'; void main() {}",
      'test/w_test.dart': "import 'package:ui/widget.dart'; void main() {}",
    };
    Map<String, Object> run(Set<String> changed) =>
        plan(changed, before: files, after: files);
    expect(selected(run({'tool/helper.dart'})), [
      'test/c_test.dart',
      'test/probe_test.dart',
    ]);
    expect(selected(run({'packages/ui/lib/widget.dart'})), [
      'test/probe_test.dart',
      'test/w_test.dart',
    ]);
    // Package sources are not probe-only: unimported ones need proof.
    expect(run({'packages/ui/lib/unused.dart'})['mode'], 'full');
    // A library's other tests are not probe-only; only its goldens are.
    expect(run({'packages/ui/test/widget_test.dart'})['mode'], 'full');
  });
  test('test configs wrap every test beneath them', () {
    final files = {
      ...fixture,
      'test/support/fonts.dart': 'const fonts = 1;',
      'test/fonts_test.dart': "import 'support/fonts.dart'; void main() {}",
      'test/ui/flutter_test_config.dart':
          "import '../support/fonts.dart'; void testExecutable() {}",
      'test/ui/deep/screen_test.dart': 'void main() {}',
      'test/goldens/flutter_test_config.dart': 'void testExecutable() {}',
    };
    Map<String, Object> run(
      Set<String> changed, {
      Map<String, String> extra = const {},
    }) => plan(changed, before: files, after: {...files, ...extra});
    expect(selected(run({'test/support/fonts.dart'})), [
      'test/fonts_test.dart',
      'test/ui/deep/screen_test.dart',
    ]);
    expect(selected(run({'test/ui/flutter_test_config.dart'})), [
      'test/ui/deep/screen_test.dart',
    ]);
    // A config with no root test beneath it belongs to its own gate.
    expect(
      selected(run({'lib/a.dart', 'test/goldens/flutter_test_config.dart'})),
      ['test/a_test.dart'],
    );
    expect(
      run(
        {'test/flutter_test_config.dart'},
        extra: {'test/flutter_test_config.dart': 'void testExecutable() {}'},
      )['mode'],
      'full',
    );
  });
  test('fixtures, assets, native and unknown inputs retain full suite', () {
    for (final input in [
      'assets/font.ttf',
      'assets/branding/new_icon.png',
      'test/fixture.json',
      'test/chats/fixtures/README.md',
      'assets/audio/README.md',
      'packages/ui/test/notes.md',
      'test/chats/fixtures/thread.json',
      'test/flutter_test_config.dart',
      'lib/data/seed.json',
      'packages/ui/assets/mark.png',
      'ios/Runner/Info.plist',
      'android/app/build.gradle',
      'macos/Runner/AppDelegate.swift',
      'web/index.html',
      'new_root/input.txt',
      'Makefile',
    ]) {
      for (final changed in [
        {input},
        {input, 'lib/a.dart'},
      ]) {
        final result = probedPlan(changed);
        expect(result['mode'], 'full', reason: input);
      }
    }
    expect(plan({'lib/a.dart'}, full: true)['mode'], 'full');
    expect(plan({})['mode'], 'full');
  });
  test('unresolved, malformed and untested source fail conservatively', () {
    expect(
      plan(
        {'lib/a.dart'},
        after: {...fixture, 'lib/a.dart': "import 'missing.dart';"},
      )['mode'],
      'full',
    );
    expect(
      plan(
        {'lib/a.dart'},
        after: {...fixture, 'lib/a.dart': 'void broken('},
      )['mode'],
      'full',
    );
    expect(
      plan(
        {'lib/untested.dart'},
        after: {...fixture, 'lib/untested.dart': 'const x = 1;'},
      )['mode'],
      'full',
    );
    expect(
      () => selectFlutterTests(before: {}, after: {}, changed: {}),
      throwsStateError,
    );
  });
}
