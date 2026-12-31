import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:test/test.dart';

import '../../tool/architecture/check_ui_composition_contracts.dart';

void main() {
  test(
    'imperative identity matches Node generation and ignores source formatting',
    () {
      final identity = imperativePageIdentity(
        sourcePath: 'lib/open.dart',
        presentationExpression: '(_) => const FixtureScreen( )',
        fullscreenDialogExpression: 'true',
      );
      expect(
        identity,
        'lib/open.dart:596bceec245cd3c8ada59e961cbfb7109c76626490ae131dc0fbc54acd8ca79d',
      );
      expect(
        imperativePageIdentity(
          sourcePath: 'lib/open.dart',
          presentationExpression: '(_) => const OtherScreen()',
          fullscreenDialogExpression: 'true',
        ),
        isNot(identity),
      );
      expect(
        imperativePageIdentity(
          sourcePath: 'lib/open.dart',
          presentationExpression: '(_) => const FixtureScreen()',
        ),
        isNot(identity),
      );
    },
  );

  test('screen schema accepts exactly the analyzer layout vocabulary', () {
    final schema =
        jsonDecode(
              repoFile(
                'design/screens/catch.screens.schema.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final definitions = (schema[r'$defs'] as Map).cast<String, Object?>();
    final layoutExpression = (definitions['layoutExpression'] as Map)
        .cast<String, Object?>();
    final schemaExpressions = (layoutExpression['enum'] as List<Object?>)
        .cast<String>()
        .toSet();

    expect(schemaExpressions, catchScreenLayoutOwnerExpressions);
  });

  test('canonical layout constructors match the analyzer vocabulary', () {
    expect(
      canonicalLayoutConstructorVocabularyFailures(
        root: Directory.current.absolute.path,
      ),
      isEmpty,
    );
  });

  test('rejects an unregistered public layout constructor', () {
    final failures = canonicalLayoutConstructorVocabularyFailures(
      root: Directory(
        'test/tool/fixtures/layout_constructor_vocabulary',
      ).absolute.path,
    );

    expect(failures, hasLength(1));

    expect(
      failures,
      contains(
        allOf(
          contains(screenLayoutConstructorVocabularyCode),
          contains('CatchScreen.experimental'),
        ),
      ),
    );
  });

  for (final owner in <(String, String)>[
    ('root', 'CatchScreen'),
    ('root', 'CatchViewScreen'),
    ('pushed-route', 'CatchScreen'),
    ('pushed-route', 'CatchViewScreen'),
    ('immersive', 'CatchScreen.fullBleed'),
    ('standalone', 'CatchScreen'),
    ('standalone', 'CatchScreen.fullBleed'),
    ('step-flow', 'CatchScreen'),
    ('step-flow', 'CatchScreen.fullBleed'),
  ]) {
    test('accepts a ${owner.$1} owner drawing ${owner.$2}', () {
      final constructor = owner.$2 == 'CatchViewScreen'
          ? 'CatchViewScreen(views: views)'
          : '${owner.$2}(body: const SizedBox())';
      expect(
        _evaluate(
          'Object build() => $constructor;',
          family: owner.$1,
          expression: owner.$2,
        ),
        isEmpty,
      );
    });
  }

  for (final family in <String>['root', 'pushed-route', 'standalone']) {
    test('accepts a $family owner drawing the fixed system frame', () {
      expect(
        _evaluate(
          'Object build() => CatchScreen.fixed(body: const SizedBox());',
          family: family,
        ),
        isEmpty,
      );
    });
  }

  for (final owner in <(String, String)>[
    ('root', 'CatchScreen.fullBleed'),
    ('pushed-route', 'CatchScreen.fullBleed'),
    ('pushed-route', 'CatchNavigationViewport'),
    ('immersive', 'CatchScreen'),
    ('standalone', 'CatchViewScreen'),
    ('step-flow', 'CatchNavigationViewport'),
    ('root', 'CatchLegacyScreen'),
    ('media-hero', 'CatchScreen'),
    ('adaptive-workspace', 'CatchNavigationViewport'),
  ]) {
    test('rejects a ${owner.$1} owner drawing ${owner.$2}', () {
      expect(
        _evaluate(
          'Object build() => ${owner.$2}(body: const SizedBox());',
          family: owner.$1,
          expression: owner.$2,
        ),
        contains(
          allOf(contains(screenLayoutFamilyCode), contains('cannot be owned')),
        ),
      );
    });
  }

  test('accepts the owner on both branches of a conditional', () {
    expect(
      _evaluate('''
  Object build(bool loading) => loading
      ? CatchScreen(body: Center(child: content))
      : CatchScreen(body: content);
'''),
      isEmpty,
    );
  });

  test('proves conditional owners through local values and helpers', () {
    expect(
      _evaluate('''
  Object build(bool loading) {
    final screen = _screen(loading);
    return screen;
  }

  Object _screen(bool loading) => switch (loading) {
    true => CatchScreen(body: loadingContent),
    false => CatchScreen(body: content),
  };
'''),
      isEmpty,
    );
  });

  test('rejects an unknown branch in a switch helper', () {
    expect(
      _evaluate('''
  Object build(bool loading) => _screen(loading);

  Object _screen(bool loading) => switch (loading) {
    true => const LegacyLoadingFrame(),
    false => CatchScreen(body: content),
  };
'''),
      contains(contains('every ExampleScreen build/return')),
    );
  });

  test('follows a reachable local layout-owner builder', () {
    expect(
      _evaluate('''
  Object build() {
    Object buildFrame() => CatchScreen(body: const SizedBox());

    return buildFrame();
  }
'''),
      isEmpty,
    );
  });

  test('rejects an owner mentioned only by a dead helper', () {
    expect(
      _evaluate('''
  Object build() => const SizedBox();

  Object deadHelper() => CatchScreen(body: const SizedBox());
'''),
      contains(contains('build/return tree')),
    );
  });

  test('a dead helper cannot bless a different returned owner', () {
    expect(
      _evaluate('''
  Object build() => CatchScreen.fullBleed(body: const SizedBox());

  Object deadHelper() => CatchScreen(body: const SizedBox());
'''),
      contains(contains('does not instantiate')),
    );
  });

  test('rejects one rogue build return beside a canonical terminal', () {
    expect(
      _evaluate('''
  Object build(bool rogue) {
    if (rogue) return const SizedBox();
    return CatchScreen(body: const SizedBox());
  }
'''),
      contains(contains('every ExampleScreen build/return')),
    );
  });

  test('rejects a canonical owner hidden in a behavior callback', () {
    expect(
      _evaluate('''
  Object build() => GestureDetector(
    onTap: () => CatchScreen(body: const SizedBox()),
    child: const SizedBox(),
  );
'''),
      contains(contains('does not instantiate')),
    );
  });

  test('rejects an unapproved callback merely named builder', () {
    expect(
      _evaluate('''
  Object build() => BehaviorOnlyWrapper(
    builder: () => CatchScreen(body: const SizedBox()),
    child: const SizedBox(),
  );
'''),
      contains(contains('does not instantiate')),
    );
  });

  test('accepts canonical terminals in every widget-builder callback', () {
    expect(
      _evaluate('''
  Object build() => CatchAsyncBoundary<Object>(
    loadingBuilder: (_) => CatchScreen(body: const SizedBox()),
    errorBuilder: (_, __, ___) => CatchScreen(body: const SizedBox()),
    builder: (_, __) => CatchScreen(body: const SizedBox()),
  );
'''),
      isEmpty,
    );
  });

  test('rejects one widget-builder callback without the owner', () {
    expect(
      _evaluate('''
  Object build() => CatchAsyncBoundary<Object>(
    loadingBuilder: (_) => const SizedBox(),
    builder: (_, __) => CatchScreen(body: const SizedBox()),
  );
'''),
      contains(contains('every ExampleScreen build/return')),
    );
  });

  test('accepts a separately contracted same-family state delegate', () {
    expect(
      _evaluate(
        '''
  Object build(bool loading) {
    if (loading) return const ExampleLoadingScreen();
    return CatchScreen(body: const SizedBox());
  }
''',
        terminalOwnerDelegates: const <String>{'ExampleLoadingScreen'},
      ),
      isEmpty,
    );
  });

  test(
    'resolved terminal proof cannot replace a direct owner construction',
    () {
      expect(
        _evaluate(
          'Object build() => const RegisteredRootDelegate();',
          family: 'root',
          resolvedTerminalOwnerProof: true,
        ),
        contains(contains('does not instantiate')),
      );
    },
  );

  test('accepts one Stack root plane with conditional positioned overlays', () {
    expect(
      _evaluate(
        '''
  Object build(bool showOverlay) => Stack(
    children: [
      CatchScreen.fullBleed(body: const MapCanvas()),
      if (showOverlay) Positioned(child: const MapLauncher()),
    ],
  );
''',
        family: 'immersive',
        expression: 'CatchScreen.fullBleed',
      ),
      isEmpty,
    );
  });

  test('a registered map may draw the plain frame on wide windows', () {
    const source = '''
  Object build(bool wide) => wide
      ? CatchScreen.fixed(topBar: bar, body: const MapCanvas())
      : CatchScreen.fullBleed(body: const MapCanvas());
''';
    expect(
      _evaluate(
        source,
        family: 'immersive',
        terminalOwnerDelegates: const <String>{'CatchScreen.fullBleed'},
      ),
      isEmpty,
    );
    expect(
      _evaluate(source, family: 'immersive'),
      contains(contains('immersive cannot be owned by CatchScreen')),
    );
  });

  group('full-bleed frames outside the registry', () {
    final registered = registeredFullBleedOwners(<Map<String, Object?>>[
      <String, Object?>{
        'screen.map': <String, Object?>{
          'owners': <Object?>[
            <String, Object?>{
              'file': 'lib/map_screen.dart',
              'symbol': 'MapScreen',
              'expression': 'CatchScreen.fullBleed',
            },
            <String, Object?>{
              'file': 'lib/splash_screen.dart',
              'symbol': 'SplashScreen',
              'expression': 'CatchScreen',
            },
          ],
        },
      },
    ]);

    List<String> failures(String path, String source) =>
        unregisteredFullBleedFailures(
          relativePath: path,
          unit: parseString(content: source).unit,
          registeredOwners: registered,
        );

    test('accepts the registered map', () {
      expect(
        failures(
          'lib/map_screen.dart',
          'class MapScreen { Object build() => CatchScreen.fullBleed(body: m); }',
        ),
        isEmpty,
      );
    });

    test('rejects one no route reaches, and one inside a callback', () {
      expect(
        failures(
          'lib/splash_screen.dart',
          'class SplashScreen { Object build() => '
              'const CatchScreen.fullBleed(body: m); }',
        ),
        contains(contains('SplashScreen draws CatchScreen.fullBleed')),
      );
      expect(
        failures(
          'lib/app.dart',
          'Object app() => App(home: (c) => CatchScreen.fullBleed(body: m));',
        ),
        hasLength(1),
      );
    });
  });

  test('rejects a second non-positioned Stack screen plane', () {
    expect(
      _evaluate('''
  Object build() => Stack(
    children: [
      CatchScreen(body: const SizedBox()),
      const SizedBox.expand(),
    ],
  );
''', family: 'root'),
      contains(contains('every ExampleScreen build/return')),
    );
  });

  test('does not follow a same-named helper through a qualified call', () {
    expect(
      _evaluate('''
  Object build() => external.buildPane();

  Object buildPane() => CatchScreen(body: const SizedBox());
'''),
      contains(contains('does not instantiate')),
    );
  });

  test('rejects a rogue conditional child branch around an owner', () {
    expect(
      _evaluate('''
  Object build(bool rogue) => Decorator(
    child: rogue
        ? const SizedBox()
        : CatchScreen(body: const SizedBox()),
  );
'''),
      contains(contains('every ExampleScreen build/return')),
    );
  });

  test('does not accept a layout expression mentioned only in a comment', () {
    expect(
      _evaluate('''
  // CatchScreen is the intended owner.
  Object build() => const SizedBox();
'''),
      contains(contains('does not instantiate')),
    );
  });

  test('collects named-constructor layout owners from the AST', () {
    final instantiations = terminalLayoutOwnerInstantiations('''
class ExampleScreen {
  Object build() => CatchScreen.fullBleed(
    body: const SizedBox(),
  );
}
''');

    expect(
      instantiations.map((instantiation) => instantiation.signature),
      contains('CatchScreen.fullBleed'),
    );
  });
}

List<String> _evaluate(
  String members, {
  String family = 'pushed-route',
  String expression = 'CatchScreen',
  Set<String> terminalOwnerDelegates = const <String>{},
  bool resolvedTerminalOwnerProof = false,
}) => evaluateLayoutOwnerContract(
  screenId: 'screen.fixture',
  owner: <String, Object?>{
    'symbol': 'ExampleScreen',
    'family': family,
    'expression': expression,
    'bodyGeometry': 'standard',
    'topEdge': 'safe-area',
  },
  declarationSource:
      '''
class ExampleScreen {
$members
}
''',
  terminalOwnerDelegates: terminalOwnerDelegates,
  resolvedTerminalOwnerProof: resolvedTerminalOwnerProof,
);
