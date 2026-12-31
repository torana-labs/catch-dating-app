import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:catch_ui_lints/source_roots.dart';
import 'package:crypto/crypto.dart';

const screenRegistryConformanceCode = 'catch_screen_registry_conformance';
const screenTopBarConformanceCode = 'catch_screen_top_bar_conformance';
const screenLayoutFamilyCode = 'catch_screen_layout_family_conformance';
const screenRouteOwnerBindingCode = 'catch_screen_route_owner_binding';
const screenScaffoldOwnershipCode = 'catch_screen_scaffold_ownership';
const screenLayoutConstructorVocabularyCode =
    'catch_screen_layout_constructor_vocabulary';

/// The files that build the apps' GoRouter graphs, in route-inventory order
/// (tool/ui_capture/check_route_inventory.mjs). Only these may construct a
/// GoRoute; a shared page is declared once in each graph that mounts it, and
/// its inventory row comes from the first graph.
const canonicalRouterFiles = <String>[
  'apps/consumer/lib/routing/consumer_router.dart',
  'apps/host/lib/routing/host_router.dart',
];
const _hostWorkspaceDestinationLibrary =
    'package:catch_host_app/routing/host_router.dart';
const _screenCoveragePath = 'design/screens/screen_coverage.json';
const _routeInventoryScript = 'tool/ui_capture/check_route_inventory.mjs';
const _registryScript = 'tool/design/lib/screen_registries.mjs';

/// The screen frame. Its widget and the State that builds it own the one
/// Material `Scaffold` construction in the repository.
const _canonicalScreenPath =
    'packages/catch_ui/lib/src/patterns/catch_screen.dart';
const _canonicalScaffoldOwner = 'CatchScreen';
const _canonicalViewScreenPath =
    'packages/catch_ui/lib/src/patterns/catch_view_screen.dart';
const _canonicalNavigationViewportPath =
    'packages/catch_ui/lib/src/patterns/catch_navigation_viewport.dart';

/// The design system's screen frame. Every redrawn screen composes it: root
/// destinations, pushed screens, standalone routes such as the app's sign-in
/// steps, and step flows.
const _systemScreenExpression = 'CatchScreen';

/// The design system's frame for a root screen with switched views (People
/// with Messages and Forms, an event's tabs): one header, one switcher, and
/// each view's body. A view switch changes the view, never the page.
const _viewScreenExpression = 'CatchViewScreen';

/// The system frame drawn edge to edge: maps.
const _fullBleedScreenExpression = 'CatchScreen.fullBleed';

/// The system frame holding a body that owns its scrolling (a message list,
/// a pane layout). It is the same frame as [_systemScreenExpression], so a
/// screen contract names it as that.
const _fixedScreenConstructor = 'CatchScreen.fixed';

/// Closed vocabulary shared with the screen-contract schema.
///
/// [test/tool/ui_composition_contracts_test.dart] rejects drift between this
/// executable analyzer vocabulary and the JSON schema accepted by CI.
const catchScreenLayoutOwnerExpressions = <String>{
  'CatchNavigationViewport',
  _systemScreenExpression,
  _fullBleedScreenExpression,
  _viewScreenExpression,
};

const _canonicalLayoutConstructorsByPath = <String, Map<String, Set<String>>>{
  _canonicalScreenPath: <String, Set<String>>{
    'CatchScreen': <String>{
      _systemScreenExpression,
      _fixedScreenConstructor,
      _fullBleedScreenExpression,
    },
  },
  _canonicalViewScreenPath: <String, Set<String>>{
    'CatchViewScreen': <String>{_viewScreenExpression},
  },
  _canonicalNavigationViewportPath: <String, Set<String>>{
    'CatchNavigationViewport': <String>{'CatchNavigationViewport'},
  },
};

const _familyExpressions = <String, Set<String>>{
  'root': <String>{
    'CatchNavigationViewport',
    _systemScreenExpression,
    _viewScreenExpression,
  },
  // A pushed page may switch its own views in place, as a program does.
  'pushed-route': <String>{_systemScreenExpression, _viewScreenExpression},
  'immersive': <String>{_fullBleedScreenExpression},
  'standalone': <String>{_systemScreenExpression, _fullBleedScreenExpression},
  // Step flows draw the system CatchScreen frame with a step top bar; a
  // flow's welcome step may draw full bleed.
  'step-flow': <String>{_systemScreenExpression, _fullBleedScreenExpression},
};

Future<void> main(List<String> arguments) async {
  final check = arguments.contains('--check');
  final jsonIndex = arguments.indexOf('--json');
  final jsonPath = jsonIndex >= 0 && jsonIndex + 1 < arguments.length
      ? arguments[jsonIndex + 1]
      : null;
  final known = <String>{'--check', '--json'};
  for (var index = 0; index < arguments.length; index += 1) {
    final argument = arguments[index];
    if (argument == '--json') {
      index += 1;
      continue;
    }
    if (!known.contains(argument)) {
      stderr.writeln(
        'Usage: dart run tool/architecture/check_ui_composition_contracts.dart [--check] [--json PATH]',
      );
      exitCode = 64;
      return;
    }
  }

  final root = Directory.current.absolute.path;
  final registry = _readSplitRegistry(root, 'screens');
  final screenCoverage = _readJson(_fromRoot(root, _screenCoveragePath));
  final routeInventory = _deriveRouteInventory(root);
  final topBarRegistry = _readSplitRegistry(root, 'top-bar');
  final screens = (registry['screens'] as List<Object?>)
      .cast<Map<String, Object?>>();
  final layoutContracts =
      ((registry['layoutContracts'] as Map?) ?? const <Object?, Object?>{})
          .cast<String, Object?>();
  final layoutOnlyRoutes =
      ((registry['layoutOnlyRoutes'] as Map?) ?? const <Object?, Object?>{})
          .cast<String, Object?>();
  final imperativePageContracts =
      ((registry['imperativePageContracts'] as Map?) ??
              const <Object?, Object?>{})
          .cast<String, Object?>();
  final collection = _analysisContextCollection(root);
  final productionAnalysis = _ProductionAnalysis(
    root: root,
    collection: collection,
  );
  final hardFailures = <String>[];
  hardFailures.addAll(canonicalLayoutConstructorVocabularyFailures(root: root));

  _validateLayoutRegistryCoverage(
    screens,
    layoutContracts,
    layoutOnlyRoutes,
    screenCoverage,
    routeInventory,
    hardFailures,
  );
  final routeBindingStats = await _validateRouteOwnerBindings(
    root: root,
    collection: collection,
    productionAnalysis: productionAnalysis,
    layoutContracts: layoutContracts,
    layoutOnlyRoutes: layoutOnlyRoutes,
    routeInventory: routeInventory,
    hardFailures: hardFailures,
  );
  final imperativeBindingStats = await _validateImperativePageOwnerBindings(
    root: root,
    collection: collection,
    productionAnalysis: productionAnalysis,
    imperativePageContracts: imperativePageContracts,
    routeInventory: routeInventory,
    hardFailures: hardFailures,
  );

  for (final screen in screens) {
    final source = (screen['source'] as Map<String, Object?>?) ?? const {};
    final relativePath = source['file'] as String? ?? '';
    final absolutePath = _fromRoot(root, relativePath);
    final result = await _resolvedUnit(collection, absolutePath);
    if (result == null) {
      hardFailures.add(
        '$screenRegistryConformanceCode ${screen['id']}: analyzer could not resolve $relativePath',
      );
      continue;
    }
    hardFailures.addAll(evaluateSourceContract(screen, result.content));
  }

  for (final entry in layoutContracts.entries) {
    final contract = (entry.value as Map).cast<String, Object?>();
    final owners = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>();
    for (final owner in owners) {
      await _validateLayoutOwner(
        root: root,
        collection: collection,
        screenId: entry.key,
        owner: owner,
        terminalOwnerDelegates: _sameFamilyOwnerDelegates(owners, owner),
        terminalOwnerBindings: _sameFamilyOwnerBindings(owners, owner),
        hardFailures: hardFailures,
      );
    }
  }
  for (final entry in layoutOnlyRoutes.entries) {
    final contract = (entry.value as Map).cast<String, Object?>();
    final owners = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>();
    for (final owner in owners) {
      await _validateLayoutOwner(
        root: root,
        collection: collection,
        screenId: 'route.${entry.key}',
        owner: owner,
        terminalOwnerDelegates: _sameFamilyOwnerDelegates(owners, owner),
        terminalOwnerBindings: _sameFamilyOwnerBindings(owners, owner),
        hardFailures: hardFailures,
      );
    }
  }
  for (final entry in imperativePageContracts.entries) {
    final contract = (entry.value as Map).cast<String, Object?>();
    final owners = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>();
    for (final owner in owners) {
      await _validateLayoutOwner(
        root: root,
        collection: collection,
        screenId: 'imperative.${entry.key}',
        owner: owner,
        terminalOwnerDelegates: _sameFamilyOwnerDelegates(owners, owner),
        terminalOwnerBindings: _sameFamilyOwnerBindings(owners, owner),
        hardFailures: hardFailures,
      );
    }
  }

  await _validateProductionScaffoldOwnership(productionAnalysis, hardFailures);
  final fullBleedOwners = registeredFullBleedOwners(<Map<String, Object?>>[
    layoutContracts,
    layoutOnlyRoutes,
    imperativePageContracts,
  ]);
  for (final unit in await productionAnalysis.units()) {
    hardFailures.addAll(
      unregisteredFullBleedFailures(
        relativePath: unit.relativePath,
        unit: unit.result.unit,
        registeredOwners: fullBleedOwners,
      ),
    );
  }
  _validateMediaHeroes(root, screens, topBarRegistry, hardFailures);

  final report = <String, Object?>{
    'version': 4,
    'complete': hardFailures.isEmpty,
    'screenCount': screens.length,
    'layoutContractCount': layoutContracts.length,
    'layoutOnlyRouteCount': layoutOnlyRoutes.length,
    'renderedRouteBindingCount': routeBindingStats.renderedRoutes,
    'reachableOwnerDeclarationBindingCount': routeBindingStats.ownerBindings,
    'imperativePageRouteSiteCount': imperativeBindingStats.sites,
    'imperativePageTargetCount': imperativeBindingStats.targets,
    'reachableImperativeOwnerDeclarationBindingCount':
        imperativeBindingStats.ownerBindings,
    'hardFailures': hardFailures,
  };
  final encoded = const JsonEncoder.withIndent('  ').convert(report);
  if (jsonPath != null) File(jsonPath).writeAsStringSync('$encoded\n');

  if (hardFailures.isNotEmpty) {
    stderr.writeln('Catch UI composition contract check failed:');
    for (final failure in hardFailures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'Catch UI composition contracts passed '
    '(${screens.length} screens, ${layoutContracts.length} typed screen layout contracts, '
    '${layoutOnlyRoutes.length} layout-only routes, ${routeBindingStats.renderedRoutes} rendered route bindings, '
    '${routeBindingStats.ownerBindings} reachable route-to-declaration bindings, '
    '${imperativeBindingStats.sites} imperative page sites across ${imperativeBindingStats.targets} targets, '
    '${imperativeBindingStats.ownerBindings} reachable imperative target-to-declaration bindings, '
    'zero unauthorized Material Scaffold constructions or subclasses).',
  );
  if (!check) {
    stdout.writeln('Run with --check to use this as a blocking gate.');
  }
}

List<String> canonicalLayoutConstructorVocabularyFailures({
  required String root,
}) {
  final failures = <String>[];
  for (final pathEntry in _canonicalLayoutConstructorsByPath.entries) {
    final relativePath = pathEntry.key;
    final absolutePath = _fromRoot(root, relativePath);
    final file = File(absolutePath);
    if (!file.existsSync()) {
      failures.add(
        '$screenLayoutConstructorVocabularyCode: missing canonical source $relativePath',
      );
      continue;
    }
    final unit = parseString(
      content: file.readAsStringSync(),
      path: absolutePath,
      throwIfDiagnostics: false,
    ).unit;
    final classes = <String, ClassDeclaration>{
      for (final declaration in unit.declarations.whereType<ClassDeclaration>())
        declaration.namePart.typeName.lexeme: declaration,
    };
    for (final classEntry in pathEntry.value.entries) {
      final className = classEntry.key;
      final declaration = classes[className];
      if (declaration == null) {
        failures.add(
          '$screenLayoutConstructorVocabularyCode: $className is not declared in $relativePath',
        );
        continue;
      }
      final actual = declaration.body.members
          .whereType<ConstructorDeclaration>()
          .map((constructor) => constructor.name?.lexeme)
          .where((name) => name == null || !name.startsWith('_'))
          .map((name) => name == null ? className : '$className.$name')
          .toSet();
      final expected = classEntry.value;
      final missing = expected.difference(actual).toList()..sort();
      final unexpected = actual.difference(expected).toList()..sort();
      if (missing.isEmpty && unexpected.isEmpty) continue;
      failures.add(
        '$screenLayoutConstructorVocabularyCode: $className public constructors in $relativePath drifted'
        '${missing.isEmpty ? '' : '; missing ${missing.join(', ')}'}'
        '${unexpected.isEmpty ? '' : '; unregistered ${unexpected.join(', ')}'}',
      );
    }
  }
  return failures;
}

List<String> evaluateSourceContract(
  Map<String, Object?> screen,
  String sourceText,
) {
  final hardFailures = <String>[];
  final id = screen['id'] as String? ?? '<missing-screen>';
  final source = (screen['source'] as Map<String, Object?>?) ?? const {};
  final symbol = source['symbol'] as String? ?? '';
  final relativePath = source['file'] as String? ?? '';
  if (symbol.isEmpty ||
      !RegExp(
        '\\b(?:class|mixin|enum|extension\\s+type)\\s+${RegExp.escape(symbol)}\\b',
      ).hasMatch(sourceText)) {
    hardFailures.add(
      '$screenRegistryConformanceCode $id: symbol $symbol is not declared by $relativePath',
    );
  }

  final statePolicy =
      (screen['statePolicy'] as Map<String, Object?>?) ?? const {};
  final declaredStates = ((screen['states'] as List<Object?>?) ?? const [])
      .cast<Map<String, Object?>>()
      .map((state) => state['kind'] == 'populated' ? 'data' : state['kind'])
      .whereType<String>()
      .toSet();
  for (final required
      in ((statePolicy['requiredStates'] as List<Object?>?) ?? const [])) {
    if (!declaredStates.contains(required)) {
      hardFailures.add(
        '$screenRegistryConformanceCode $id: statePolicy requires unregistered state $required',
      );
    }
  }

  final topBar = (screen['topBar'] as Map<String, Object?>?) ?? const {};
  final role = topBar['role'] as String? ?? '';
  final expression = topBar['expression'] as String? ?? '';
  if (<String>{
        'screen',
        'compact',
        'identity',
        'step-flow',
        'inline',
      }.contains(role) &&
      !sourceText.contains(expression)) {
    hardFailures.add(
      '$screenTopBarConformanceCode $id: $relativePath does not contain registered $expression',
    );
  }

  return hardFailures;
}

Set<String> _sameFamilyOwnerDelegates(
  List<Map<String, Object?>> owners,
  Map<String, Object?> owner,
) {
  final family = owner['family'];
  final symbol = owner['symbol'];
  final expression = owner['expression'];
  final delegates = <String>{};
  for (final candidate in owners) {
    if (candidate['family'] != family ||
        !_ownerRoutesOverlap(candidate, owner) ||
        (candidate['symbol'] == symbol &&
            candidate['expression'] == expression)) {
      continue;
    }
    final value = candidate['symbol'] == symbol
        ? candidate['expression']
        : candidate['symbol'];
    if (value is String) delegates.add(value);
  }
  return delegates;
}

Set<DeclarationBinding> _sameFamilyOwnerBindings(
  List<Map<String, Object?>> owners,
  Map<String, Object?> owner,
) {
  final family = owner['family'];
  final symbol = owner['symbol'];
  final expression = owner['expression'];
  final bindings = <DeclarationBinding>{};
  for (final candidate in owners) {
    if (candidate['family'] != family ||
        !_ownerRoutesOverlap(candidate, owner) ||
        (candidate['symbol'] == symbol &&
            candidate['expression'] == expression) ||
        candidate['symbol'] == symbol) {
      continue;
    }
    final file = candidate['file'];
    final candidateSymbol = candidate['symbol'];
    if (file is String && candidateSymbol is String) {
      bindings.add(DeclarationBinding(file: file, symbol: candidateSymbol));
    }
  }
  return bindings;
}

bool _ownerRoutesOverlap(
  Map<String, Object?> first,
  Map<String, Object?> second,
) {
  final firstRoutes = ((first['routes'] as List<Object?>?) ?? const [])
      .whereType<String>()
      .toSet();
  final secondRoutes = ((second['routes'] as List<Object?>?) ?? const [])
      .whereType<String>()
      .toSet();
  return firstRoutes.intersection(secondRoutes).isNotEmpty;
}

List<String> evaluateLayoutOwnerContract({
  required String screenId,
  required Map<String, Object?> owner,
  required String declarationSource,
  Set<String> terminalOwnerDelegates = const <String>{},
  bool resolvedTerminalOwnerProof = false,
}) {
  final failures = <String>[];
  final family = owner['family'] as String? ?? '';
  final expression = owner['expression'] as String? ?? '';
  final instantiations = terminalLayoutOwnerInstantiations(declarationSource);
  final matchingInstantiations = instantiations
      .where((instantiation) => instantiation.signature == expression)
      .toList();
  final allowedExpressions = _familyExpressions[family];
  // A map with a top bar on wide windows draws the plain frame there. The
  // same declaration must still be registered as full bleed.
  final immersiveWideFrame =
      family == 'immersive' &&
      expression == _systemScreenExpression &&
      terminalOwnerDelegates.contains(_fullBleedScreenExpression);
  if (!immersiveWideFrame &&
      (allowedExpressions == null ||
          !allowedExpressions.contains(expression))) {
    failures.add(
      '$screenLayoutFamilyCode $screenId: $family cannot be owned by $expression',
    );
  }
  if (matchingInstantiations.isEmpty) {
    failures.add(
      '$screenLayoutFamilyCode $screenId: ${owner['symbol']} build/return tree does not instantiate registered owner $expression',
    );
  }
  final acceptedTerminalOwners = <String>{
    expression,
    ...terminalOwnerDelegates,
  };
  if (matchingInstantiations.isNotEmpty &&
      !terminalLayoutOwnerOnEveryBranch(
        declarationSource,
        acceptedTerminalOwners,
      ) &&
      !resolvedTerminalOwnerProof) {
    failures.add(
      '$screenLayoutFamilyCode $screenId: every ${owner['symbol']} build/return terminal must resolve to the registered $family layout family',
    );
  }
  return failures;
}

/// Returns layout constructions reachable from a declaration's actual
/// `build`/function return tree.
///
/// It deliberately ignores unreferenced members and local values. It follows
/// same-declaration helpers and values that the returned expression
/// references, so a dead helper cannot satisfy a registered screen contract.
List<LayoutOwnerInstantiation> terminalLayoutOwnerInstantiations(
  String declarationSource,
) {
  final unit = parseString(
    content: declarationSource,
    throwIfDiagnostics: false,
  ).unit;
  if (unit.declarations.isEmpty) return const <LayoutOwnerInstantiation>[];
  final graph = _LayoutOwnerTerminalGraph(unit.declarations.first);
  final instantiations = <LayoutOwnerInstantiation>[];
  for (final root in graph.reachableRoots()) {
    final visitor = _LayoutOwnerInstantiationVisitor();
    root.accept(visitor);
    instantiations.addAll(visitor.instantiations);
  }
  return instantiations;
}

/// Proves that every statically reachable widget-producing branch terminates
/// in one of [acceptedSignatures]. Behavior-only callbacks (for example,
/// `onTap`) are deliberately excluded, while widget-builder callbacks and
/// transparent `child`/`body` wrappers are followed.
bool terminalLayoutOwnerOnEveryBranch(
  String declarationSource,
  Set<String> acceptedSignatures,
) {
  final unit = parseString(
    content: declarationSource,
    throwIfDiagnostics: false,
  ).unit;
  if (unit.declarations.isEmpty || acceptedSignatures.isEmpty) return false;
  return _LayoutOwnerTerminalGraph(
    unit.declarations.first,
  ).everyTerminalUses(acceptedSignatures);
}

const _transparentWidgetArgumentNames = <String>{
  'child',
  'body',
  'page',
  'master',
  'detail',
  'sliver',
};

const _widgetBuilderArgumentNames = <String>{
  'builder',
  'data',
  'dataBuilder',
  'emptyBuilder',
  'error',
  'errorBuilder',
  'loading',
  'loadingBuilder',
  'orElse',
};

const _widgetBuilderOwnerSignatures = <String>{
  'AnimatedBuilder',
  'Builder',
  'CatchAsyncBoundary',
  'CatchViewport.box',
  'FutureBuilder',
  'LayoutBuilder',
  'ListenableBuilder',
  'StatefulBuilder',
  'StreamBuilder',
  'ValueListenableBuilder',
};

bool _isWidgetBuilderArgumentName(String name) =>
    _widgetBuilderArgumentNames.contains(name);

bool _isWidgetBuilderArgument(NamedArgument node) {
  if (!_isWidgetBuilderArgumentName(node.name.lexeme)) return false;
  final invocation = node.parent?.parent;
  final signature = switch (invocation) {
    final InstanceCreationExpression creation => _instanceCreationSignature(
      creation,
    ),
    final MethodInvocation method => _methodInvocationSignature(method),
    _ => null,
  };
  return signature != null && _widgetBuilderOwnerSignatures.contains(signature);
}

String _instanceCreationSignature(InstanceCreationExpression node) {
  final typeName = node.constructorName.type.toSource();
  final constructorName = node.constructorName.name?.name;
  return _frameSignature(
    constructorName == null ? typeName : '$typeName.$constructorName',
  );
}

/// A mode of the system frame reads as the frame itself.
String _frameSignature(String signature) =>
    signature == _fixedScreenConstructor ? _systemScreenExpression : signature;

String _resolvedInstanceCreationSignature(InstanceCreationExpression node) {
  final constructor = node.constructorName.element?.baseElement;
  if (constructor is! ConstructorElement) {
    return _instanceCreationSignature(node);
  }
  final typeName = constructor.enclosingElement.displayName;
  final constructorName = node.constructorName.name?.name;
  return _frameSignature(
    constructorName == null ? typeName : '$typeName.$constructorName',
  );
}

String _methodInvocationSignature(MethodInvocation node) {
  final target = node.target?.toSource();
  return _frameSignature(
    target == null ? node.methodName.name : '$target.${node.methodName.name}',
  );
}

final class _LayoutOwnerTerminalGraph {
  _LayoutOwnerTerminalGraph(this.declaration) {
    if (declaration case final ClassDeclaration classDeclaration) {
      for (final member in classDeclaration.body.members) {
        if (member case final MethodDeclaration method) {
          _executables[method.name.lexeme] = method.body;
        } else if (member case final FieldDeclaration field) {
          for (final variable in field.fields.variables) {
            if (variable.initializer case final initializer?) {
              (_values[variable.name.lexeme] ??= <AstNode>[]).add(initializer);
            }
          }
        }
      }
    }
  }

  final CompilationUnitMember declaration;
  final Map<String, FunctionBody> _executables = <String, FunctionBody>{};
  final Map<String, List<AstNode>> _values = <String, List<AstNode>>{};
  final Set<FunctionBody> _indexedBodies = <FunctionBody>{};

  List<FunctionBody> _entryBodies() {
    if (declaration is ClassDeclaration) {
      return switch (_executables['build']) {
        final FunctionBody build => <FunctionBody>[build],
        null => const <FunctionBody>[],
      };
    }
    if (declaration case final FunctionDeclaration function) {
      return <FunctionBody>[function.functionExpression.body];
    }
    return const <FunctionBody>[];
  }

  void _indexBody(FunctionBody body) {
    if (!_indexedBodies.add(body)) return;
    final definitions = _LayoutValueDefinitionVisitor();
    body.accept(definitions);
    for (final entry in definitions.values.entries) {
      (_values[entry.key] ??= <AstNode>[]).addAll(entry.value);
    }
    _executables.addAll(definitions.executables);
  }

  bool everyTerminalUses(Set<String> acceptedSignatures) {
    final roots = <AstNode>[];
    for (final body in _entryBodies()) {
      _indexBody(body);
      roots.addAll(_returnRoots(body));
    }
    if (roots.isEmpty) return false;
    return roots.every(
      (root) => _terminalUses(root, acceptedSignatures, visiting: <AstNode>{}),
    );
  }

  bool _terminalUses(
    AstNode node,
    Set<String> acceptedSignatures, {
    required Set<AstNode> visiting,
  }) {
    if (!visiting.add(node)) return false;
    try {
      if (node case final ParenthesizedExpression expression) {
        return _terminalUses(
          expression.expression,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final AwaitExpression expression) {
        return _terminalUses(
          expression.expression,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final AsExpression expression) {
        return _terminalUses(
          expression.expression,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final ConditionalExpression expression) {
        return _terminalUses(
              expression.thenExpression,
              acceptedSignatures,
              visiting: visiting,
            ) &&
            _terminalUses(
              expression.elseExpression,
              acceptedSignatures,
              visiting: visiting,
            );
      }
      if (node case final SwitchExpression expression) {
        return expression.cases.isNotEmpty &&
            expression.cases.every(
              (branch) => _terminalUses(
                branch.expression,
                acceptedSignatures,
                visiting: visiting,
              ),
            );
      }
      if (node case final SimpleIdentifier identifier) {
        final values = _values[identifier.name];
        return values != null &&
            values.isNotEmpty &&
            values.every(
              (value) =>
                  _terminalUses(value, acceptedSignatures, visiting: visiting),
            );
      }
      if (node case final InstanceCreationExpression creation) {
        final signature = _instanceCreationSignature(creation);
        if (acceptedSignatures.contains(signature)) return true;
        if (signature == 'Stack') {
          return _stackRootPlanesUse(
            creation.argumentList,
            acceptedSignatures,
            visiting: visiting,
          );
        }
        return _transparentInvocationUses(
          signature,
          creation.argumentList,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final MethodInvocation invocation) {
        final signature = _methodInvocationSignature(invocation);
        if (acceptedSignatures.contains(signature)) return true;
        if (signature == 'Stack') {
          return _stackRootPlanesUse(
            invocation.argumentList,
            acceptedSignatures,
            visiting: visiting,
          );
        }
        if (invocation.target == null) {
          final helper = _executables[invocation.methodName.name];
          if (helper != null) {
            _indexBody(helper);
            final roots = _returnRoots(helper);
            return roots.isNotEmpty &&
                roots.every(
                  (root) => _terminalUses(
                    root,
                    acceptedSignatures,
                    visiting: visiting,
                  ),
                );
          }
        }
        return _transparentInvocationUses(
          signature,
          invocation.argumentList,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final FunctionExpressionInvocation invocation) {
        return _terminalUses(
          invocation.function,
          acceptedSignatures,
          visiting: visiting,
        );
      }
      if (node case final FunctionExpression function) {
        _indexBody(function.body);
        final roots = _returnRoots(function.body);
        return roots.isNotEmpty &&
            roots.every(
              (root) =>
                  _terminalUses(root, acceptedSignatures, visiting: visiting),
            );
      }
      return false;
    } finally {
      visiting.remove(node);
    }
  }

  bool _transparentInvocationUses(
    String signature,
    ArgumentList arguments,
    Set<String> acceptedSignatures, {
    required Set<AstNode> visiting,
  }) {
    final named = arguments.arguments.whereType<NamedArgument>().toList();
    final builders = named
        .where(
          (argument) =>
              _widgetBuilderOwnerSignatures.contains(signature) &&
              _isWidgetBuilderArgumentName(argument.name.lexeme),
        )
        .map((argument) => argument.argumentExpression)
        .toList();
    if (builders.isNotEmpty) {
      return builders.every(
        (builder) =>
            _terminalUses(builder, acceptedSignatures, visiting: visiting),
      );
    }

    final content = named
        .where(
          (argument) =>
              _transparentWidgetArgumentNames.contains(argument.name.lexeme),
        )
        .map((argument) => argument.argumentExpression)
        .toList();
    return content.isNotEmpty &&
        content.every(
          (child) =>
              _terminalUses(child, acceptedSignatures, visiting: visiting),
        );
  }

  bool _stackRootPlanesUse(
    ArgumentList arguments,
    Set<String> acceptedSignatures, {
    required Set<AstNode> visiting,
  }) {
    final children = _namedArgumentExpression(arguments, 'children');
    if (children is! ListLiteral || children.elements.isEmpty) return false;
    final first = children.elements.first;
    if (first is! Expression || _isPositionedStackOverlay(first)) return false;
    if (!_terminalUses(first, acceptedSignatures, visiting: visiting)) {
      return false;
    }
    return children.elements.skip(1).every(_stackElementIsPositionedOverlay);
  }

  bool _stackElementIsPositionedOverlay(CollectionElement element) {
    if (element is Expression) {
      return _isPositionedStackOverlay(element);
    }
    if (element is IfElement) {
      return _stackElementIsPositionedOverlay(element.thenElement) &&
          (element.elseElement == null ||
              _stackElementIsPositionedOverlay(element.elseElement!));
    }
    return false;
  }

  Iterable<AstNode> reachableRoots() sync* {
    final pendingBodies = <FunctionBody>[];
    if (declaration is ClassDeclaration) {
      if (_executables['build'] case final build?) pendingBodies.add(build);
    } else if (declaration case final FunctionDeclaration function) {
      pendingBodies.add(function.functionExpression.body);
    }
    final visitedBodies = <FunctionBody>{};
    final pendingRoots = <AstNode>[];
    final visitedRoots = <AstNode>{};

    while (pendingBodies.isNotEmpty || pendingRoots.isNotEmpty) {
      while (pendingBodies.isNotEmpty) {
        final body = pendingBodies.removeLast();
        if (!visitedBodies.add(body)) continue;
        _indexBody(body);
        pendingRoots.addAll(_returnRoots(body));
      }
      if (pendingRoots.isEmpty) continue;
      final root = pendingRoots.removeLast();
      if (!visitedRoots.add(root)) continue;
      yield root;

      final dependencies = _LayoutTerminalDependencyVisitor();
      root.accept(dependencies);
      for (final name in dependencies.names) {
        if (_executables[name] case final executable?) {
          pendingBodies.add(executable);
        }
        pendingRoots.addAll(_values[name] ?? const <AstNode>[]);
      }
    }
  }

  List<AstNode> _returnRoots(FunctionBody body) {
    if (body case final ExpressionFunctionBody expressionBody) {
      return <AstNode>[expressionBody.expression];
    }
    final visitor = _DirectReturnExpressionVisitor();
    body.accept(visitor);
    return visitor.expressions;
  }
}

Expression? _namedArgumentExpression(ArgumentList arguments, String name) =>
    arguments.arguments
        .whereType<NamedArgument>()
        .where((argument) => argument.name.lexeme == name)
        .firstOrNull
        ?.argumentExpression;

bool _isPositionedStackOverlay(Expression expression) {
  Expression current = expression;
  while (current is ParenthesizedExpression) {
    current = current.expression;
  }
  final signature = switch (current) {
    final InstanceCreationExpression creation => _instanceCreationSignature(
      creation,
    ),
    final MethodInvocation invocation => _methodInvocationSignature(invocation),
    _ => null,
  };
  if (signature == null) return false;
  return signature == 'Positioned' ||
      signature.startsWith('Positioned.') ||
      signature == 'PositionedDirectional' ||
      signature.startsWith('PositionedDirectional.');
}

final class _DirectReturnExpressionVisitor extends RecursiveAstVisitor<void> {
  final List<AstNode> expressions = <AstNode>[];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // A callback is traversed when its containing terminal expression is
    // evaluated, not while finding returns from the enclosing build method.
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    if (node.expression case final expression?) expressions.add(expression);
  }
}

final class _LayoutValueDefinitionVisitor extends RecursiveAstVisitor<void> {
  final Map<String, List<AstNode>> values = <String, List<AstNode>>{};
  final Map<String, FunctionBody> executables = <String, FunctionBody>{};

  void _add(String name, AstNode value) =>
      (values[name] ??= <AstNode>[]).add(value);

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Callback-local values belong to that callback and are indexed only when
    // the callback is followed as a widget-producing builder.
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.initializer case final initializer?) {
      _add(node.name.lexeme, initializer);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (node.leftHandSide case final SimpleIdentifier identifier) {
      _add(identifier.name, node.rightHandSide);
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitFunctionDeclarationStatement(FunctionDeclarationStatement node) {
    final function = node.functionDeclaration;
    executables[function.name.lexeme] = function.functionExpression.body;
  }
}

final class _LayoutTerminalDependencyVisitor extends RecursiveAstVisitor<void> {
  final Set<String> names = <String>{};

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.argumentExpression case final FunctionExpression callback) {
      if (_isWidgetBuilderArgument(node)) {
        callback.body.accept(this);
      }
      return;
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Positional and behavior callbacks cannot contribute a screen terminal.
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_isUnqualifiedLayoutDependency(node)) names.add(node.name);
    super.visitSimpleIdentifier(node);
  }
}

bool _isUnqualifiedLayoutDependency(SimpleIdentifier node) {
  final parent = node.parent;
  if (parent is PrefixedIdentifier || parent is PropertyAccess) return false;
  if (parent is MethodInvocation) {
    return identical(parent.methodName, node) && parent.target == null;
  }
  if (parent is ConstructorName || parent is NamedType) return false;
  return true;
}

List<int> rawScaffoldLines(String sourceText) {
  final unit = parseString(content: sourceText, throwIfDiagnostics: false).unit;
  return _rawScaffoldLines(unit);
}

void _validateLayoutRegistryCoverage(
  List<Map<String, Object?>> screens,
  Map<String, Object?> layoutContracts,
  Map<String, Object?> layoutOnlyRoutes,
  Map<String, Object?> screenCoverage,
  Map<String, Object?> routeInventory,
  List<String> hardFailures,
) {
  final coverageRows =
      ((screenCoverage['routes'] as List<Object?>?) ?? const [])
          .cast<Map<String, Object?>>();
  final coverageByRoute = <String, Map<String, Object?>>{
    for (final row in coverageRows)
      if (row['routeId'] case final String routeId) routeId: row,
  };
  final renderKindByRoute = <String, String>{
    for (final row
        in ((routeInventory['routes'] as List<Object?>?) ?? const [])
            .cast<Map<String, Object?>>())
      if (row['id'] case final String routeId)
        if (row['renderKind'] case final String renderKind) routeId: renderKind,
  };
  hardFailures.addAll(
    evaluateRouteCoveragePresentationContracts(
      coverageRows: coverageRows,
      renderKindByRoute: renderKindByRoute,
    ),
  );
  final screenIds = screens
      .map((screen) => screen['id'])
      .whereType<String>()
      .toSet();
  final layoutIds = layoutContracts.keys.toSet();
  for (final missing in screenIds.difference(layoutIds).toList()..sort()) {
    hardFailures.add(
      '$screenLayoutFamilyCode $missing: missing typed layout contract',
    );
  }
  for (final orphan in layoutIds.difference(screenIds).toList()..sort()) {
    hardFailures.add(
      '$screenLayoutFamilyCode $orphan: layout contract has no registered screen',
    );
  }
  for (final screen in screens) {
    final screenId = screen['id'] as String?;
    if (screenId == null || !layoutContracts.containsKey(screenId)) continue;
    final contract = (layoutContracts[screenId] as Map).cast<String, Object?>();
    final owners = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>();
    final registeredRoutes = ((screen['routes'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>()
        .map((route) => route['id'])
        .whereType<String>()
        .toSet();
    final renderedRoutes = registeredRoutes
        .where((route) => renderKindByRoute[route] != 'redirect')
        .toSet();
    final redirectTo = contract['redirectTo'] as String?;
    if (redirectTo != null) {
      for (final route in registeredRoutes) {
        final coverage = coverageByRoute[route];
        if (coverage?['status'] != 'alias' ||
            coverage?['canonicalRouteId'] != redirectTo) {
          hardFailures.add(
            '$screenLayoutFamilyCode $screenId: redirect route $route must be an alias of $redirectTo',
          );
        }
      }
      continue;
    }
    final ownedRoutes = <String>{};
    for (final owner in owners) {
      for (final route
          in ((owner['routes'] as List<Object?>?) ?? const [])
              .whereType<String>()) {
        ownedRoutes.add(route);
      }
    }
    hardFailures.addAll(
      evaluateLayoutFamilyConsistency(screenId: screenId, owners: owners),
    );
    for (final missing
        in renderedRoutes.difference(ownedRoutes).toList()..sort()) {
      hardFailures.add(
        '$screenLayoutFamilyCode $screenId: route $missing has no typed layout owner',
      );
    }
    for (final orphan
        in ownedRoutes.difference(renderedRoutes).toList()..sort()) {
      hardFailures.add(
        '$screenLayoutFamilyCode $screenId: owner references unregistered route $orphan',
      );
    }
    for (final route in renderedRoutes) {
      if (coverageByRoute[route]?['status'] != 'contracted') {
        hardFailures.add(
          '$screenLayoutFamilyCode $screenId: rendered route $route must be contracted coverage',
        );
      }
    }
    for (final route in registeredRoutes.difference(renderedRoutes)) {
      if (coverageByRoute[route]?['status'] != 'alias') {
        hardFailures.add(
          '$screenLayoutFamilyCode $screenId: redirect route $route must use alias coverage',
        );
      }
    }
  }

  final registeredRoutes = screens
      .expand(
        (screen) => ((screen['routes'] as List<Object?>?) ?? const [])
            .cast<Map<String, Object?>>()
            .map((route) => route['id'])
            .whereType<String>(),
      )
      .toSet();
  for (final routeEntry in layoutOnlyRoutes.entries) {
    if (registeredRoutes.contains(routeEntry.key)) {
      hardFailures.add(
        '$screenLayoutFamilyCode route.${routeEntry.key}: layout-only route duplicates a registered screen route',
      );
    }
    final contract = (routeEntry.value as Map).cast<String, Object?>();
    final ownerRoutes = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>()
        .expand(
          (owner) => ((owner['routes'] as List<Object?>?) ?? const [])
              .whereType<String>(),
        )
        .toSet();
    if (ownerRoutes.length != 1 || !ownerRoutes.contains(routeEntry.key)) {
      hardFailures.add(
        '$screenLayoutFamilyCode route.${routeEntry.key}: layout-only owners must reference exactly ${routeEntry.key}',
      );
    }
  }

  final allTypedRoutes = <String>{
    ...registeredRoutes,
    ...layoutOnlyRoutes.keys,
  };
  for (final row in coverageRows) {
    final routeId = row['routeId'] as String? ?? '';
    final status = row['status'] as String? ?? '';
    if (status == 'contracted' && !registeredRoutes.contains(routeId)) {
      hardFailures.add(
        '$screenLayoutFamilyCode route.$routeId: contracted route is absent from the screen layout registry',
      );
    } else if (status == 'excluded' && !layoutOnlyRoutes.containsKey(routeId)) {
      hardFailures.add(
        '$screenLayoutFamilyCode route.$routeId: rendered design-parity exclusion still needs a layout-only contract',
      );
    } else if (status == 'alias') {
      final canonicalRouteId = row['canonicalRouteId'] as String? ?? '';
      if (!allTypedRoutes.contains(canonicalRouteId)) {
        hardFailures.add(
          '$screenLayoutFamilyCode route.$routeId: alias target $canonicalRouteId has no typed layout contract',
        );
      }
    }
  }
}

List<String> evaluateLayoutFamilyConsistency({
  required String screenId,
  required List<Map<String, Object?>> owners,
}) {
  final familiesByRoute = <String, Set<String>>{};
  for (final owner in owners) {
    final family = owner['family'] as String? ?? '';
    for (final route
        in ((owner['routes'] as List<Object?>?) ?? const [])
            .whereType<String>()) {
      (familiesByRoute[route] ??= <String>{}).add(family);
    }
  }
  final failures = <String>[];
  for (final entry in familiesByRoute.entries) {
    if (entry.value.length > 1) {
      final families = entry.value.toList()..sort();
      failures.add(
        '$screenLayoutFamilyCode $screenId: route ${entry.key} mixes layout families ${families.join(', ')}',
      );
    }
  }
  return failures;
}

List<String> evaluateRouteCoveragePresentationContracts({
  required List<Map<String, Object?>> coverageRows,
  required Map<String, String> renderKindByRoute,
}) {
  final failures = <String>[];
  final seenCoverage = <String>{};
  for (final row in coverageRows) {
    final routeId = row['routeId'] as String? ?? '';
    if (routeId.isEmpty || !seenCoverage.add(routeId)) {
      failures.add(
        '$screenLayoutFamilyCode route.$routeId: coverage route IDs must be unique and non-empty',
      );
    }
    final status = row['status'] as String? ?? '';
    final renderKind = renderKindByRoute[routeId];
    if (renderKind == null) {
      failures.add(
        '$screenLayoutFamilyCode route.$routeId: route inventory has no presentation kind',
      );
      continue;
    }
    if (status == 'planned') {
      failures.add(
        '$screenLayoutFamilyCode route.$routeId: planned coverage cannot bypass the zero-debt composition gate',
      );
    }
    if (status == 'alias' && renderKind != 'redirect') {
      failures.add(
        '$screenLayoutFamilyCode route.$routeId: rendered $renderKind route cannot use alias coverage',
      );
    } else if (status != 'alias' && renderKind == 'redirect') {
      failures.add(
        '$screenLayoutFamilyCode route.$routeId: redirect-only route must use alias coverage',
      );
    }
  }
  for (final routeId
      in renderKindByRoute.keys.toSet().difference(seenCoverage).toList()
        ..sort()) {
    failures.add(
      '$screenLayoutFamilyCode route.$routeId: route inventory entry has no coverage contract',
    );
  }
  return failures;
}

List<String> evaluateRouteOwnerReachability({
  required String routeId,
  required String? renderKind,
  required String? presentationExpression,
  required String? presentationTarget,
  required Iterable<DeclarationBinding> requiredOwners,
  required Set<DeclarationBinding> reachableDeclarations,
}) {
  if (renderKind == 'redirect') return const <String>[];
  final failures = <String>[];
  if (renderKind != 'builder' && renderKind != 'pageBuilder') {
    failures.add(
      '$screenRouteOwnerBindingCode route.$routeId: rendered route must declare builder or pageBuilder presentation',
    );
  }
  if (presentationExpression == null || presentationExpression.trim().isEmpty) {
    failures.add(
      '$screenRouteOwnerBindingCode route.$routeId: route inventory has no presentation expression',
    );
  }
  if (presentationTarget == null || presentationTarget.trim().isEmpty) {
    failures.add(
      '$screenRouteOwnerBindingCode route.$routeId: route inventory has no presentation target',
    );
  }
  for (final owner in requiredOwners) {
    if (!reachableDeclarations.contains(owner)) {
      failures.add(
        '$screenRouteOwnerBindingCode route.$routeId: registered owner ${owner.symbol} in ${owner.file} is not reachable from the GoRoute presentation',
      );
    }
  }
  return failures;
}

Future<({int renderedRoutes, int ownerBindings})> _validateRouteOwnerBindings({
  required String root,
  required AnalysisContextCollection collection,
  required _ProductionAnalysis productionAnalysis,
  required Map<String, Object?> layoutContracts,
  required Map<String, Object?> layoutOnlyRoutes,
  required Map<String, Object?> routeInventory,
  required List<String> hardFailures,
}) async {
  final inventoryRows =
      ((routeInventory['routes'] as List<Object?>?) ?? const [])
          .cast<Map<String, Object?>>();
  final inventoryByRoute = <String, Map<String, Object?>>{
    for (final row in inventoryRows)
      if (row['id'] case final String routeId) routeId: row,
  };
  final ownersByRoute = <String, Set<DeclarationBinding>>{};
  for (final contracts in <Map<String, Object?>>[
    layoutContracts,
    layoutOnlyRoutes,
  ]) {
    for (final contractValue in contracts.values) {
      final contract = (contractValue as Map).cast<String, Object?>();
      for (final owner
          in ((contract['owners'] as List<Object?>?) ?? const [])
              .cast<Map<String, Object?>>()) {
        final file = owner['file'] as String? ?? '';
        final symbol = owner['symbol'] as String? ?? '';
        final binding = DeclarationBinding(file: file, symbol: symbol);
        for (final route
            in ((owner['routes'] as List<Object?>?) ?? const [])
                .whereType<String>()) {
          (ownersByRoute[route] ??= <DeclarationBinding>{}).add(binding);
        }
      }
    }
  }

  final resolvedByRoute = <String, _ResolvedRoutePresentation>{};
  final resolvedRouteFiles = <String, Set<String>>{};
  final resolvedRouteRanks = <String, int>{};
  final units = await productionAnalysis.units();
  for (final unresolved in productionAnalysis.unresolvedPaths) {
    hardFailures.add(
      '$screenRouteOwnerBindingCode route: analyzer could not resolve $unresolved',
    );
  }
  for (final unit in units) {
    final visitor = _GoRoutePresentationVisitor(
      relativePath: unit.relativePath,
      lineInfo: unit.result.unit.lineInfo,
    );
    unit.result.unit.accept(visitor);
    for (final construction in visitor.constructions) {
      final location = '${construction.relativePath}:${construction.line}';
      final routerRank = canonicalRouterFiles.indexOf(
        construction.relativePath,
      );
      if (routerRank == -1) {
        hardFailures.add(
          '$screenRouteOwnerBindingCode $location: GoRoute construction is outside the canonical route graphs',
        );
      }
      if (construction.kind != _RouteConstructionKind.constructor) {
        hardFailures.add(
          '$screenRouteOwnerBindingCode $location: ${construction.kind.label} returning GoRoute is not inventory-safe; construct GoRoute directly in ${canonicalRouterFiles.join(' or ')}',
        );
      } else if (!construction.inventorySafeConstructor) {
        hardFailures.add(
          '$screenRouteOwnerBindingCode $location: ${construction.routeType} resolves to GoRoute but aliases and subclasses bypass textual inventory generation',
        );
      }
      if (construction.problem case final String problem) {
        hardFailures.add('$screenRouteOwnerBindingCode $location: $problem');
      }
      final routeId = construction.routeId;
      if (routeId == null) continue;
      // A shared page is constructed once per route graph.
      if (!(resolvedRouteFiles[routeId] ??= <String>{}).add(
        construction.relativePath,
      )) {
        hardFailures.add(
          '$screenRouteOwnerBindingCode route.$routeId: analyzer resolved more than one named GoRoute construction in ${construction.relativePath}',
        );
        continue;
      }
      // The inventory row holds the first graph's presentation.
      final presentation = construction.presentation;
      final rank = routerRank == -1 ? canonicalRouterFiles.length : routerRank;
      if (presentation != null &&
          rank <
              (resolvedRouteRanks[routeId] ??
                  canonicalRouterFiles.length + 1)) {
        resolvedByRoute[routeId] = presentation;
        resolvedRouteRanks[routeId] = rank;
      }
    }
  }
  final resolvedRouteIds = resolvedRouteFiles.keys.toSet();

  for (final routeId in resolvedRouteIds.difference(
    inventoryByRoute.keys.toSet(),
  )) {
    hardFailures.add(
      '$screenRouteOwnerBindingCode route.$routeId: analyzer resolved a named GoRoute that is absent from the generated route inventory',
    );
  }
  for (final routeId in inventoryByRoute.keys.toSet().difference(
    resolvedRouteIds,
  )) {
    hardFailures.add(
      '$screenRouteOwnerBindingCode route.$routeId: generated route inventory entry was not resolved as a named GoRoute construction',
    );
  }
  final graph = _PresentationReachabilityGraph(
    root: root,
    collection: collection,
  );

  for (final row in inventoryRows) {
    final routeId = row['id'] as String? ?? '';
    final renderKind = row['renderKind'] as String?;
    if (renderKind == 'redirect') continue;
    final expression = row['presentationExpression'] as String?;
    final target = row['presentationTarget'] as String?;
    final routePresentation = resolvedByRoute[routeId];
    if (routePresentation == null) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode route.$routeId: no named GoRoute presentation was resolved',
      );
      continue;
    }
    if (routePresentation.renderKind != renderKind) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode route.$routeId: inventory render kind $renderKind does not match resolved ${routePresentation.renderKind}',
      );
    }
    final resolvedExpression = _normalizeDartExpression(
      routePresentation.expression.toSource(),
    );
    if (resolvedExpression != expression) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode route.$routeId: inventory presentation expression `$expression` does not match resolved `$resolvedExpression`',
      );
    }
    final roots = routePresentation.rootsForTarget(target ?? '', root);
    if (roots.isEmpty) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode route.$routeId: resolved GoRoute expression does not reference presentation target ${target ?? '<missing>'}',
      );
    }
    final reachable = await graph.reachableDeclarations(roots);
    hardFailures.addAll(
      evaluateRouteOwnerReachability(
        routeId: routeId,
        renderKind: renderKind,
        presentationExpression: expression,
        presentationTarget: target,
        requiredOwners: ownersByRoute[routeId] ?? const <DeclarationBinding>{},
        reachableDeclarations: reachable,
      ),
    );
  }

  for (final routeId in ownersByRoute.keys) {
    if (!inventoryByRoute.containsKey(routeId)) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode route.$routeId: registered owner route is absent from the generated route inventory',
      );
    }
  }
  return (
    renderedRoutes: inventoryRows
        .where((row) => row['renderKind'] != 'redirect')
        .length,
    ownerBindings: ownersByRoute.values.fold<int>(
      0,
      (total, owners) => total + owners.length,
    ),
  );
}

List<String> evaluateImperativePageContractCoverage({
  required List<Map<String, Object?>> inventoryRows,
  required Map<String, Object?> imperativePageContracts,
}) {
  final failures = <String>[];
  final seenSites = <String>{};
  final inventoryTargets = <String>{};
  for (final row in inventoryRows) {
    final siteId = row['siteId'] as String? ?? '';
    final sourcePath = row['sourcePath'] as String? ?? '';
    final ordinal = row['ordinal'] as int?;
    final expression = row['presentationExpression'] as String? ?? '';
    final target = row['presentationTarget'] as String? ?? '';
    if (siteId.isEmpty || !seenSites.add(siteId)) {
      failures.add(
        '$screenRouteOwnerBindingCode imperative.$siteId: site IDs must be unique and non-empty',
      );
    }
    if (sourcePath.isEmpty || ordinal == null || ordinal < 1) {
      failures.add(
        '$screenRouteOwnerBindingCode imperative.$siteId: inventory source path and positive ordinal are required',
      );
    }
    if (expression.isEmpty || target.isEmpty) {
      failures.add(
        '$screenRouteOwnerBindingCode imperative.$siteId: presentation expression and target are required',
      );
    }
    if (target.isNotEmpty) inventoryTargets.add(target);
  }

  final contractTargets = imperativePageContracts.keys.toSet();
  for (final target
      in inventoryTargets.difference(contractTargets).toList()..sort()) {
    failures.add(
      '$screenRouteOwnerBindingCode imperative.$target: analyzer inventory target has no typed layout contract',
    );
  }
  for (final target
      in contractTargets.difference(inventoryTargets).toList()..sort()) {
    failures.add(
      '$screenRouteOwnerBindingCode imperative.$target: typed layout contract has no generated MaterialPageRoute target',
    );
  }
  for (final entry in imperativePageContracts.entries) {
    final contract = (entry.value as Map?)?.cast<String, Object?>();
    final owners = (contract?['owners'] as List<Object?>?) ?? const [];
    if (owners.isEmpty) {
      failures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: typed layout contract must register at least one owner',
      );
      continue;
    }
    final families = owners
        .whereType<Map>()
        .map((owner) => owner['family'])
        .whereType<String>()
        .toSet();
    if (families.length > 1) {
      final sorted = families.toList()..sort();
      failures.add(
        '$screenLayoutFamilyCode imperative.${entry.key}: target mixes layout families ${sorted.join(', ')}',
      );
    }
  }
  return failures;
}

List<String> evaluateImperativePageOwnerReachability({
  required String siteId,
  required String? presentationExpression,
  required String? presentationTarget,
  required Iterable<DeclarationBinding> requiredOwners,
  required Set<DeclarationBinding> reachableDeclarations,
}) {
  final failures = <String>[];
  if (presentationExpression == null || presentationExpression.trim().isEmpty) {
    failures.add(
      '$screenRouteOwnerBindingCode imperative.$siteId: route inventory has no presentation expression',
    );
  }
  if (presentationTarget == null || presentationTarget.trim().isEmpty) {
    failures.add(
      '$screenRouteOwnerBindingCode imperative.$siteId: route inventory has no presentation target',
    );
  }
  if (requiredOwners.isEmpty) {
    failures.add(
      '$screenRouteOwnerBindingCode imperative.$siteId: presentation target has no typed layout owner',
    );
  }
  for (final owner in requiredOwners) {
    if (!reachableDeclarations.contains(owner)) {
      failures.add(
        '$screenRouteOwnerBindingCode imperative.$siteId: registered owner ${owner.symbol} in ${owner.file} is not reachable from the MaterialPageRoute builder',
      );
    }
  }
  return failures;
}

Future<({int sites, int targets, int ownerBindings})>
_validateImperativePageOwnerBindings({
  required String root,
  required AnalysisContextCollection collection,
  required _ProductionAnalysis productionAnalysis,
  required Map<String, Object?> imperativePageContracts,
  required Map<String, Object?> routeInventory,
  required List<String> hardFailures,
}) async {
  final inventoryRows =
      ((routeInventory['imperativePageRoutes'] as List<Object?>?) ?? const [])
          .cast<Map<String, Object?>>();
  hardFailures.addAll(
    evaluateImperativePageContractCoverage(
      inventoryRows: inventoryRows,
      imperativePageContracts: imperativePageContracts,
    ),
  );

  final ownersByTarget = <String, Set<DeclarationBinding>>{};
  for (final entry in imperativePageContracts.entries) {
    final contract = (entry.value as Map).cast<String, Object?>();
    final owners = ((contract['owners'] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>();
    ownersByTarget[entry.key] = {
      for (final owner in owners)
        DeclarationBinding(
          file: owner['file'] as String? ?? '',
          symbol: owner['symbol'] as String? ?? '',
        ),
    };
  }

  final inventoryBySite = <String, Map<String, Object?>>{
    for (final row in inventoryRows)
      if (row['siteId'] case final String siteId) siteId: row,
  };
  final resolvedBySite = <String, _ResolvedImperativePagePresentation>{};
  final units = await productionAnalysis.units();
  for (final unresolved in productionAnalysis.unresolvedPaths) {
    hardFailures.add(
      '$screenRouteOwnerBindingCode imperative: analyzer could not resolve $unresolved',
    );
  }
  for (final unit in units) {
    final visitor = _ImperativePageRouteVisitor(
      relativePath: unit.relativePath,
      lineInfo: unit.result.unit.lineInfo,
    );
    unit.result.unit.accept(visitor);
    for (final presentation in visitor.presentations) {
      if (resolvedBySite.containsKey(presentation.siteId)) {
        hardFailures.add(
          '$screenRouteOwnerBindingCode imperative.${presentation.siteId}: analyzer resolved a duplicate construction site',
        );
      } else {
        resolvedBySite[presentation.siteId] = presentation;
      }
    }
  }

  final graph = _PresentationReachabilityGraph(
    root: root,
    collection: collection,
  );
  for (final entry in resolvedBySite.entries) {
    final resolved = entry.value;
    if (!resolved.inventorySupported) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: ${resolved.routeType} is a full-screen PageRoute reached through ${resolved.kind.label}, but only direct MaterialPageRoute construction is inventory-supported',
      );
      continue;
    }
    final row = inventoryBySite[entry.key];
    if (row == null) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: production MaterialPageRoute construction is absent from the generated inventory',
      );
      continue;
    }
    final expression = row['presentationExpression'] as String?;
    final target = row['presentationTarget'] as String?;
    final fullscreenDialogExpression =
        row['fullscreenDialogExpression'] as String?;
    if (resolved.expression == null) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: MaterialPageRoute must declare a builder',
      );
      continue;
    }
    final resolvedExpression = _normalizeDartExpression(
      resolved.expression!.toSource(),
    );
    if (resolvedExpression != expression) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: inventory presentation expression `$expression` does not match resolved `$resolvedExpression`',
      );
    }
    final resolvedFullscreenDialog = resolved.fullscreenDialog == null
        ? null
        : _normalizeDartExpression(resolved.fullscreenDialog!.toSource());
    if (resolvedFullscreenDialog != fullscreenDialogExpression) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: inventory fullscreenDialog expression `$fullscreenDialogExpression` does not match resolved `$resolvedFullscreenDialog`',
      );
    }
    final roots = resolved.rootsForTarget(target ?? '', root);
    if (roots.isEmpty) {
      hardFailures.add(
        '$screenRouteOwnerBindingCode imperative.${entry.key}: resolved MaterialPageRoute builder does not reference presentation target ${target ?? '<missing>'}',
      );
    }
    final reachable = await graph.reachableDeclarations(roots);
    hardFailures.addAll(
      evaluateImperativePageOwnerReachability(
        siteId: '${entry.key} (line ${resolved.line})',
        presentationExpression: expression,
        presentationTarget: target,
        requiredOwners: ownersByTarget[target] ?? const <DeclarationBinding>{},
        reachableDeclarations: reachable,
      ),
    );
  }

  for (final siteId in inventoryBySite.keys.toSet().difference(
    resolvedBySite.keys.toSet(),
  )) {
    hardFailures.add(
      '$screenRouteOwnerBindingCode imperative.$siteId: generated inventory site was not resolved as a Flutter MaterialPageRoute construction',
    );
  }

  return (
    sites: resolvedBySite.length,
    targets: ownersByTarget.length,
    ownerBindings: ownersByTarget.values.fold<int>(
      0,
      (total, owners) => total + owners.length,
    ),
  );
}

String _normalizeDartExpression(String value) {
  final result = StringBuffer();
  String? quote;
  var escaped = false;
  for (var index = 0; index < value.length; index += 1) {
    final char = value[index];
    if (quote != null) {
      result.write(char);
      if (escaped) {
        escaped = false;
      } else if (char == r'\') {
        escaped = true;
      } else if (char == quote) {
        quote = null;
      }
      continue;
    }
    if (char == "'" || char == '"') {
      quote = char;
      result.write(char);
      continue;
    }
    if (RegExp(r'\s').hasMatch(char)) {
      var nextIndex = index + 1;
      while (nextIndex < value.length &&
          RegExp(r'\s').hasMatch(value[nextIndex])) {
        nextIndex += 1;
      }
      final previous = result.isEmpty
          ? ''
          : result.toString()[result.length - 1];
      final next = nextIndex < value.length ? value[nextIndex] : '';
      if (RegExp(r'[A-Za-z0-9_$]').hasMatch(previous) &&
          RegExp(r'[A-Za-z0-9_$]').hasMatch(next)) {
        result.write(' ');
      }
      index = nextIndex - 1;
      continue;
    }
    if (char == ',') {
      var nextIndex = index + 1;
      while (nextIndex < value.length &&
          RegExp(r'\s').hasMatch(value[nextIndex])) {
        nextIndex += 1;
      }
      if (nextIndex < value.length &&
          const <String>{')', ']', '}'}.contains(value[nextIndex])) {
        continue;
      }
    }
    result.write(char);
  }
  return result.toString();
}

Future<void> _validateLayoutOwner({
  required String root,
  required AnalysisContextCollection collection,
  required String screenId,
  required Map<String, Object?> owner,
  required Set<String> terminalOwnerDelegates,
  required Set<DeclarationBinding> terminalOwnerBindings,
  required List<String> hardFailures,
}) async {
  final relativePath = owner['file'] as String? ?? '';
  final symbol = owner['symbol'] as String? ?? '';
  final absolutePath = _fromRoot(root, relativePath);
  final result = await _resolvedUnit(collection, absolutePath);
  if (result == null) {
    hardFailures.add(
      '$screenLayoutFamilyCode $screenId: analyzer could not resolve owner $relativePath',
    );
    return;
  }
  final declaration = _namedDeclaration(result.unit, symbol);
  if (declaration == null) {
    hardFailures.add(
      '$screenLayoutFamilyCode $screenId: owner symbol $symbol is not declared by $relativePath',
    );
    return;
  }
  final declarationSource = result.content.substring(
    declaration.offset,
    declaration.end,
  );
  final expression = owner['expression'] as String? ?? '';
  final resolvedTerminalOwnerProof = await _ResolvedLayoutOwnerTerminalProof(
    root: root,
    collection: collection,
    acceptedSignatures: <String>{expression},
    acceptedOwnerBindings: terminalOwnerBindings,
  ).everyTerminalUses(_ReachTarget(file: relativePath, symbol: symbol));
  hardFailures.addAll(
    evaluateLayoutOwnerContract(
      screenId: screenId,
      owner: owner,
      declarationSource: declarationSource,
      terminalOwnerDelegates: terminalOwnerDelegates,
      resolvedTerminalOwnerProof: resolvedTerminalOwnerProof,
    ),
  );
}

Future<void> _validateProductionScaffoldOwnership(
  _ProductionAnalysis productionAnalysis,
  List<String> hardFailures,
) async {
  for (final unit in await productionAnalysis.units()) {
    hardFailures.addAll(
      resolvedScaffoldOwnershipFailures(
        relativePath: unit.relativePath,
        unit: unit.result.unit,
      ),
    );
  }
}

/// Every declaration the screen registry names as a full-bleed owner: the one
/// approved list of screens drawn with no top bar, dock or status banner.
Set<DeclarationBinding> registeredFullBleedOwners(
  Iterable<Map<String, Object?>> contractGroups,
) => <DeclarationBinding>{
  for (final contracts in contractGroups)
    for (final contract in contracts.values.cast<Map<Object?, Object?>>())
      for (final owner
          in ((contract['owners'] as List<Object?>?) ?? const [])
              .cast<Map<Object?, Object?>>())
        if (owner['expression'] == _fullBleedScreenExpression)
          if ((owner['file'], owner['symbol']) case (
            final String file,
            final String symbol,
          ))
            DeclarationBinding(file: file, symbol: symbol),
};

/// Full-bleed frames drawn outside [registeredOwners]. The route checks see
/// only what a route reaches; a splash or an app builder is not a route.
List<String> unregisteredFullBleedFailures({
  required String relativePath,
  required CompilationUnit unit,
  required Set<DeclarationBinding> registeredOwners,
}) {
  final failures = <String>[];
  for (final declaration in unit.declarations) {
    final visitor = _FullBleedVisitor();
    declaration.accept(visitor);
    for (final node in visitor.nodes) {
      final symbol = switch (declaration) {
        ClassDeclaration(:final namePart) => namePart.typeName.lexeme,
        FunctionDeclaration(:final name) => name.lexeme,
        _ => '',
      };
      if (registeredOwners.contains(
        DeclarationBinding(file: relativePath, symbol: symbol),
      )) {
        continue;
      }
      final line = unit.lineInfo.getLocation(node.offset).lineNumber;
      failures.add(
        '$screenLayoutFamilyCode $relativePath:$line: $symbol draws '
        '$_fullBleedScreenExpression but the screen registry does not name it '
        'as a full-bleed owner. Draw CatchScreen, or register the map.',
      );
    }
  }
  return failures;
}

List<String> resolvedScaffoldOwnershipFailures({
  required String relativePath,
  required CompilationUnit unit,
  String canonicalScaffoldPath = _canonicalScreenPath,
}) {
  final visitor = _ResolvedScaffoldOwnershipVisitor();
  unit.accept(visitor);
  final findings = visitor.findings;
  final failures = <String>[];
  if (relativePath == canonicalScaffoldPath) {
    final canonicalOwners = _canonicalScaffoldOwners(unit);
    final allowed = findings
        .where(
          (finding) =>
              finding.kind == _ScaffoldFindingKind.construction &&
              finding.isExactScaffold &&
              canonicalOwners.any(
                (owner) =>
                    finding.node.offset >= owner.offset &&
                    finding.node.end <= owner.end,
              ),
        )
        .toList();
    if (canonicalOwners.isEmpty || allowed.length != 1) {
      failures.add(
        '$screenScaffoldOwnershipCode $canonicalScaffoldPath: exactly one analyzer-resolved Flutter Scaffold construction must be owned by $_canonicalScaffoldOwner',
      );
    }
    for (final finding in findings.where(
      (finding) => !allowed.contains(finding),
    )) {
      final line = unit.lineInfo.getLocation(finding.node.offset).lineNumber;
      failures.add(
        '$screenScaffoldOwnershipCode $relativePath:$line: ${finding.description} is outside the canonical $_canonicalScaffoldOwner owner',
      );
    }
    return failures;
  }

  for (final finding in findings) {
    final line = unit.lineInfo.getLocation(finding.node.offset).lineNumber;
    failures.add(
      '$screenScaffoldOwnershipCode $relativePath:$line: ${finding.description} is reserved for $canonicalScaffoldPath',
    );
  }
  return failures;
}

/// The declarations that may construct the one Material `Scaffold`: the
/// [_canonicalScaffoldOwner] widget and any class in the same library whose
/// analyzer-resolved supertype is Flutter's `State<CatchScreen>`. Empty when
/// the widget is missing, so the gate fails closed.
List<CompilationUnitMember> _canonicalScaffoldOwners(CompilationUnit unit) {
  final widget = _namedDeclaration(unit, _canonicalScaffoldOwner);
  final widgetElement = widget is ClassDeclaration
      ? widget.declaredFragment?.element
      : null;
  if (widget == null || widgetElement == null) {
    return const <CompilationUnitMember>[];
  }
  return <CompilationUnitMember>[
    widget,
    for (final declaration in unit.declarations.whereType<ClassDeclaration>())
      if (_isFlutterStateOf(declaration, widgetElement)) declaration,
  ];
}

bool _isFlutterStateOf(ClassDeclaration declaration, ClassElement widget) {
  final supertype = declaration.declaredFragment?.element.supertype;
  if (supertype == null ||
      !_isFlutterFrameworkInterface(
        supertype.element,
        name: 'State',
        sourceSuffixes: const ['flutter/src/widgets/framework.dart'],
      ) ||
      supertype.typeArguments.length != 1) {
    return false;
  }
  final widgetType = supertype.typeArguments.single;
  return widgetType is InterfaceType && widgetType.element == widget;
}

List<int> _rawScaffoldLines(CompilationUnit unit) {
  return _rawScaffoldNodes(
    unit,
  ).map((node) => unit.lineInfo.getLocation(node.offset).lineNumber).toList();
}

List<AstNode> _rawScaffoldNodes(CompilationUnit unit) {
  final visitor = _RawScaffoldVisitor();
  unit.accept(visitor);
  return visitor.nodes;
}

Future<ResolvedUnitResult?> _resolvedUnit(
  AnalysisContextCollection collection,
  String absolutePath,
) async {
  if (!File(absolutePath).existsSync()) return null;
  final result = await collection
      .contextFor(absolutePath)
      .currentSession
      .getResolvedUnit(absolutePath);
  return result is ResolvedUnitResult ? result : null;
}

Future<List<String>> resolveScaffoldOwnershipFailuresForFile({
  required String root,
  required String relativePath,
  String canonicalScaffoldPath = _canonicalScreenPath,
}) async {
  final collection = _analysisContextCollection(root);
  final result = await _resolvedUnit(collection, _fromRoot(root, relativePath));
  if (result == null) {
    return <String>[
      '$screenScaffoldOwnershipCode $relativePath: analyzer could not resolve source',
    ];
  }
  return resolvedScaffoldOwnershipFailures(
    relativePath: relativePath,
    unit: result.unit,
    canonicalScaffoldPath: canonicalScaffoldPath,
  );
}

Future<List<String>> resolveRouteConstructionSummariesForFile({
  required String root,
  required String relativePath,
}) async {
  final collection = _analysisContextCollection(root);
  final result = await _resolvedUnit(collection, _fromRoot(root, relativePath));
  if (result == null) {
    return <String>['unresolved:$relativePath'];
  }
  final goRouteVisitor = _GoRoutePresentationVisitor(
    relativePath: relativePath,
    lineInfo: result.unit.lineInfo,
  );
  final pageRouteVisitor = _ImperativePageRouteVisitor(
    relativePath: relativePath,
    lineInfo: result.unit.lineInfo,
  );
  result.unit.accept(goRouteVisitor);
  result.unit.accept(pageRouteVisitor);
  return <String>[
    for (final route in goRouteVisitor.constructions)
      'go-route:${route.kind.name}:${route.routeType}:${route.routeId ?? '<unnamed>'}:${route.renderKind}:${route.inventorySafeConstructor}',
    for (final route in pageRouteVisitor.presentations)
      'page-route:${route.kind.name}:${route.routeType}:${route.inventorySupported}',
  ];
}

AnalysisContextCollection _analysisContextCollection(String root) {
  final dartSdk = Directory(analysisDartSdkPath());
  final includedPaths = <String>[
    root,
    for (final nestedRoot in const <String>[
      'apps/consumer',
      'apps/host',
      'packages/catch_ui',
    ])
      if (Directory(_fromRoot(root, nestedRoot)).existsSync())
        _fromRoot(root, nestedRoot),
  ];
  return AnalysisContextCollection(
    includedPaths: includedPaths,
    sdkPath: dartSdk.path,
  );
}

List<String> analysisContextMembershipFailures({
  required String root,
  required Iterable<String> relativePaths,
}) {
  final collection = _analysisContextCollection(root);
  final failures = <String>[];
  for (final relativePath in relativePaths) {
    try {
      collection.contextFor(_fromRoot(root, relativePath));
    } on StateError {
      failures.add(relativePath);
    }
  }
  return failures;
}

String analysisDartSdkPath() {
  final candidates = <String>[];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add('$flutterRoot/bin/cache/dart-sdk');
  }

  var cursor = File(Platform.resolvedExecutable).parent;
  while (true) {
    candidates.add(cursor.path);
    candidates.add('${cursor.path}/dart-sdk');
    candidates.add('${cursor.path}/bin/cache/dart-sdk');
    final parent = cursor.parent;
    if (parent.path == cursor.path) break;
    cursor = parent;
  }

  for (final path in candidates.toSet()) {
    final executable = File('$path/bin/dart');
    final legacyLibraries = File('$path/lib/_internal/libraries.dart');
    final metadataLibraries = File(
      '$path/lib/_internal/sdk_library_metadata/lib/libraries.dart',
    );
    if (executable.existsSync() &&
        (legacyLibraries.existsSync() || metadataLibraries.existsSync())) {
      return Directory(path).absolute.path;
    }
  }
  throw StateError(
    'Could not derive a complete Dart SDK from FLUTTER_ROOT or ${Platform.resolvedExecutable}.',
  );
}

CompilationUnitMember? _namedDeclaration(CompilationUnit unit, String symbol) {
  for (final declaration in unit.declarations) {
    String? declarationName;
    if (declaration is ClassDeclaration) {
      declarationName = declaration.namePart.typeName.lexeme;
    } else if (declaration is MixinDeclaration) {
      declarationName = declaration.name.lexeme;
    } else if (declaration is EnumDeclaration) {
      declarationName = declaration.namePart.typeName.lexeme;
    } else if (declaration is ExtensionTypeDeclaration) {
      declarationName = declaration.namePart.typeName.lexeme;
    } else if (declaration is FunctionDeclaration) {
      declarationName = declaration.name.lexeme;
    }
    if (declarationName == symbol) return declaration;
  }
  return null;
}

void _validateMediaHeroes(
  String root,
  List<Map<String, Object?>> screens,
  Map<String, Object?> topBarRegistry,
  List<String> hardFailures,
) {
  final exceptionPaths =
      ((topBarRegistry['rawChromeExceptions'] as List<Object?>?) ?? const [])
          .cast<Map<String, Object?>>()
          .where((entry) => entry['expression'] == 'SliverAppBar')
          .map((entry) => entry['path'])
          .whereType<String>()
          .toList();
  for (final screen in screens.where(
    (screen) =>
        (screen['topBar'] as Map<String, Object?>?)?['role'] == 'media-hero',
  )) {
    final source = (screen['source'] as Map<String, Object?>?) ?? const {};
    final sourcePath = source['file'] as String? ?? '';
    final sourceParts = sourcePath.split('/');
    final feature = sourceParts.length > 1 ? sourceParts[1] : '';
    final matching = exceptionPaths
        .where((path) => path.contains('/$feature/'))
        .toList();
    if (matching.isEmpty ||
        !matching.any(
          (path) => File(
            _fromRoot(root, path),
          ).readAsStringSync().contains('SliverAppBar'),
        )) {
      hardFailures.add(
        '$screenTopBarConformanceCode ${screen['id']}: no registered resolved SliverAppBar media hero for feature $feature',
      );
    }
  }
}

/// The screen and top-bar registries are one file per entry; the Node loader
/// merges them exactly as the Node checks read them.
Map<String, Object?> _readSplitRegistry(String root, String name) {
  final result = Process.runSync('node', [
    _fromRoot(root, _registryScript),
    '--json',
    name,
  ], workingDirectory: root);
  if (result.exitCode != 0) {
    throw StateError(
      'Cannot read the $name registry (${result.exitCode}): ${result.stderr}',
    );
  }
  return (jsonDecode(result.stdout as String) as Map).cast<String, Object?>();
}

/// The route inventory is derived from the live routers on every run; no
/// committed copy exists to go stale.
Map<String, Object?> _deriveRouteInventory(String root) {
  final result = Process.runSync('node', [
    _fromRoot(root, _routeInventoryScript),
    '--json',
  ], workingDirectory: root);
  if (result.exitCode != 0) {
    throw StateError(
      'Cannot derive the route inventory (${result.exitCode}): ${result.stderr}',
    );
  }
  return (jsonDecode(result.stdout as String) as Map).cast<String, Object?>();
}

Map<String, Object?> _readJson(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();

String _fromRoot(String root, String relativePath) => '$root/$relativePath';

final class DeclarationBinding {
  const DeclarationBinding({required this.file, required this.symbol});

  final String file;
  final String symbol;

  @override
  bool operator ==(Object other) =>
      other is DeclarationBinding &&
      other.file == file &&
      other.symbol == symbol;

  @override
  int get hashCode => Object.hash(file, symbol);
}

final class _ProductionUnit {
  const _ProductionUnit({required this.relativePath, required this.result});

  final String relativePath;
  final ResolvedUnitResult result;
}

final class _ProductionAnalysis {
  _ProductionAnalysis({required this.root, required this.collection});

  final String root;
  final AnalysisContextCollection collection;
  Future<List<_ProductionUnit>>? _units;
  final List<String> unresolvedPaths = <String>[];

  Future<List<_ProductionUnit>> units() => _units ??= _loadUnits();

  Future<List<_ProductionUnit>> _loadUnits() async {
    final paths = <String>[];
    for (final sourceRoot in <String>[
      'lib',
      ...pagesPackageRoots,
      'apps/host/lib',
      'apps/consumer/lib',
      'packages/catch_ui/lib',
      'packages/platform/lib',
      // Each context promoted to a package, from the context map.
      for (final root in contextPackageRoots)
        root.substring(0, root.length - 1),
    ]) {
      final directory = Directory(_fromRoot(root, sourceRoot));
      if (!directory.existsSync()) continue;
      await for (final entity in directory.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relativePath = entity.path.substring(root.length + 1);
        if (_isHandAuthoredPresentationSource(relativePath)) {
          paths.add(relativePath);
        }
      }
    }
    paths.sort();
    final units = <_ProductionUnit>[];
    for (final relativePath in paths) {
      final result = await _resolvedUnit(
        collection,
        _fromRoot(root, relativePath),
      );
      if (result == null) {
        unresolvedPaths.add(relativePath);
      } else {
        units.add(_ProductionUnit(relativePath: relativePath, result: result));
      }
    }
    return units;
  }
}

final class _ResolvedImperativePagePresentation {
  const _ResolvedImperativePagePresentation({
    required this.siteId,
    required this.line,
    required this.routeType,
    required this.kind,
    required this.inventorySupported,
    required this.expression,
    required this.fullscreenDialog,
  });

  final String siteId;
  final int line;
  final String routeType;
  final _RouteConstructionKind kind;
  final bool inventorySupported;
  final Expression? expression;
  final Expression? fullscreenDialog;

  Set<_ReachTarget> rootsForTarget(String presentationTarget, String root) {
    final expression = this.expression;
    if (expression == null) return const <_ReachTarget>{};
    final visitor = _ReferencedExecutableVisitor(root);
    expression.accept(visitor);
    return visitor.elements
        .where(
          (element) =>
              _presentationNameForElement(element) == presentationTarget,
        )
        .map((element) => _reachTargetForElement(element, root))
        .whereType<_ReachTarget>()
        .toSet();
  }
}

final class _ImperativePageRouteVisitor extends RecursiveAstVisitor<void> {
  _ImperativePageRouteVisitor({
    required this.relativePath,
    required this.lineInfo,
  });

  final String relativePath;
  final LineInfo lineInfo;
  final List<_ResolvedImperativePagePresentation> presentations =
      <_ResolvedImperativePagePresentation>[];
  final _materialOccurrences = <String, int>{};
  var _unsupportedOrdinal = 0;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement) {
      final element =
          _interfaceElementForType(node.staticType) ??
          constructor.enclosingElement;
      if (_isFlutterPageRouteSubtype(element)) {
        final routeType = node.constructorName.type.toSource();
        _record(
          node: node,
          routeType: routeType,
          element: element,
          kind: _RouteConstructionKind.constructor,
          inventorySafeSpelling: _isCanonicalMaterialPageRouteSpelling(
            routeType,
          ),
          argumentList: node.argumentList,
        );
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final element = _interfaceElementForType(node.staticType);
    if (element != null && _isFlutterPageRouteSubtype(element)) {
      _record(
        node: node,
        routeType: node.staticType?.getDisplayString() ?? '<PageRoute>',
        element: element,
        kind: _RouteConstructionKind.factoryInvocation,
        inventorySafeSpelling: false,
        argumentList: node.argumentList,
      );
    }
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final element = _interfaceElementForType(node.staticType);
    if (element != null && _isFlutterPageRouteSubtype(element)) {
      _record(
        node: node,
        routeType: node.staticType?.getDisplayString() ?? '<PageRoute>',
        element: element,
        kind: _RouteConstructionKind.factoryInvocation,
        inventorySafeSpelling: false,
        argumentList: node.argumentList,
      );
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement &&
        _isFlutterPageRouteSubtype(constructor.enclosingElement)) {
      _record(
        node: node,
        routeType: node.constructorName.type.toSource(),
        element: constructor.enclosingElement,
        kind: _RouteConstructionKind.constructorTearOff,
        inventorySafeSpelling: false,
        argumentList: null,
      );
    }
    super.visitConstructorReference(node);
  }

  void _record({
    required AstNode node,
    required String routeType,
    required InterfaceElement element,
    required _RouteConstructionKind kind,
    required bool inventorySafeSpelling,
    required ArgumentList? argumentList,
  }) {
    final inventorySupported =
        kind == _RouteConstructionKind.constructor &&
        _isFlutterMaterialPageRouteInterface(element) &&
        inventorySafeSpelling;
    final arguments = _namedArguments(argumentList);
    final expression = arguments['builder'] ?? arguments['pageBuilder'];
    final fullscreen = arguments['fullscreenDialog'];
    final identity = imperativePageIdentity(
      sourcePath: relativePath,
      presentationExpression: expression?.toSource() ?? '',
      fullscreenDialogExpression: fullscreen?.toSource(),
    );
    final ordinal = inventorySupported
        ? _materialOccurrences.update(
            identity,
            (value) => value + 1,
            ifAbsent: () => 1,
          )
        : ++_unsupportedOrdinal;
    presentations.add(
      _ResolvedImperativePagePresentation(
        siteId: inventorySupported
            ? 'material-page:$identity:$ordinal'
            : 'unsupported-page-route:$relativePath:$ordinal',
        line: lineInfo.getLocation(node.offset).lineNumber,
        routeType: routeType,
        kind: kind,
        inventorySupported: inventorySupported,
        expression: arguments['builder'] ?? arguments['pageBuilder'],
        fullscreenDialog: arguments['fullscreenDialog'],
      ),
    );
  }
}

// Match the generated semantic identity; physical source positions are live
// diagnostics and do not participate in a route's canonical contract.
String imperativePageIdentity({
  required String sourcePath,
  required String presentationExpression,
  String? fullscreenDialogExpression,
}) {
  final payload = jsonEncode([
    _normalizeDartExpression(presentationExpression),
    fullscreenDialogExpression == null
        ? null
        : _normalizeDartExpression(fullscreenDialogExpression),
  ]);
  return '$sourcePath:${sha256.convert(utf8.encode(payload))}';
}

enum _RouteConstructionKind {
  constructor('direct constructor'),
  factoryInvocation('factory or constructor-alias invocation'),
  constructorTearOff('constructor tear-off');

  const _RouteConstructionKind(this.label);

  final String label;
}

final class _ResolvedRoutePresentation {
  const _ResolvedRoutePresentation({
    required this.renderKind,
    required this.expression,
  });

  final String renderKind;
  final Expression expression;

  Set<_ReachTarget> rootsForTarget(String presentationTarget, String root) {
    final visitor = _ReferencedExecutableVisitor(root);
    expression.accept(visitor);
    return visitor.elements
        .where(
          (element) =>
              _presentationNameForElement(element) == presentationTarget,
        )
        .map((element) => _reachTargetForElement(element, root))
        .whereType<_ReachTarget>()
        .toSet();
  }
}

final class _ResolvedGoRouteConstruction {
  const _ResolvedGoRouteConstruction({
    required this.relativePath,
    required this.line,
    required this.routeType,
    required this.kind,
    required this.inventorySafeConstructor,
    required this.routeId,
    required this.renderKind,
    required this.expression,
    required this.problem,
  });

  final String relativePath;
  final int line;
  final String routeType;
  final _RouteConstructionKind kind;
  final bool inventorySafeConstructor;
  final String? routeId;
  final String renderKind;
  final Expression? expression;
  final String? problem;

  _ResolvedRoutePresentation? get presentation {
    final expression = this.expression;
    if (routeId == null || expression == null) return null;
    return _ResolvedRoutePresentation(
      renderKind: renderKind,
      expression: expression,
    );
  }
}

final class _GoRoutePresentationVisitor extends RecursiveAstVisitor<void> {
  _GoRoutePresentationVisitor({
    required this.relativePath,
    required this.lineInfo,
  });

  final String relativePath;
  final LineInfo lineInfo;
  final List<_ResolvedGoRouteConstruction> constructions =
      <_ResolvedGoRouteConstruction>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement) {
      final element =
          _interfaceElementForType(node.staticType) ??
          constructor.enclosingElement;
      if (_isGoRouteSubtype(element)) {
        final routeType = node.constructorName.type.toSource();
        _record(
          node: node,
          routeType: routeType,
          kind: _RouteConstructionKind.constructor,
          inventorySafeConstructor:
              (_isGoRouteInterface(element) &&
                  _isCanonicalGoRouteSpelling(routeType)) ||
              (element.displayName == 'HostWorkspaceDestination' &&
                  element.library.uri.toString() ==
                      _hostWorkspaceDestinationLibrary &&
                  node.argumentList.arguments.whereType<NamedArgument>().any(
                    (argument) =>
                        argument.name.lexeme == 'root' &&
                        const {
                          'HostWorkspaceRoot.today',
                          'HostWorkspaceRoot.events',
                          'HostWorkspaceRoot.people',
                          'HostWorkspaceRoot.organizer',
                        }.contains(argument.argumentExpression.toSource()),
                  )),
          argumentList: node.argumentList,
        );
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final element = _interfaceElementForType(node.staticType);
    if (element != null && _isGoRouteSubtype(element)) {
      _record(
        node: node,
        routeType: node.staticType?.getDisplayString() ?? '<GoRoute>',
        kind: _RouteConstructionKind.factoryInvocation,
        inventorySafeConstructor: false,
        argumentList: node.argumentList,
      );
    }
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final element = _interfaceElementForType(node.staticType);
    if (element != null && _isGoRouteSubtype(element)) {
      if (!_isCanonicalGoRouterExecutable(node.methodName.element)) {
        _record(
          node: node,
          routeType: node.staticType?.getDisplayString() ?? '<GoRoute>',
          kind: _RouteConstructionKind.factoryInvocation,
          inventorySafeConstructor: false,
          argumentList: node.argumentList,
        );
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement &&
        _isGoRouteSubtype(constructor.enclosingElement)) {
      _record(
        node: node,
        routeType: node.constructorName.type.toSource(),
        kind: _RouteConstructionKind.constructorTearOff,
        inventorySafeConstructor: false,
        argumentList: null,
      );
    }
    super.visitConstructorReference(node);
  }

  void _record({
    required AstNode node,
    required String routeType,
    required _RouteConstructionKind kind,
    required bool inventorySafeConstructor,
    required ArgumentList? argumentList,
  }) {
    final arguments = _namedArguments(argumentList);
    final name = arguments['name'];
    final routeId = _routeIdFromNameExpression(name);
    final (renderKind, expression) = switch (arguments) {
      {'builder': final Expression expression} => ('builder', expression),
      {'pageBuilder': final Expression expression} => (
        'pageBuilder',
        expression,
      ),
      {'redirect': final Expression expression} => ('redirect', expression),
      _ => ('missing', null),
    };
    final isUnnamedRedirectOnly =
        name == null &&
        arguments.containsKey('redirect') &&
        !arguments.containsKey('builder') &&
        !arguments.containsKey('pageBuilder');
    final problem = switch ((name, routeId, expression)) {
      (final Expression _, null, _) =>
        'GoRoute name must be expressed as Routes.<id>.name',
      (null, null, _) when !isUnnamedRedirectOnly =>
        'an unnamed GoRoute is allowed only for a redirect-only legacy path',
      (_, final String _, null) =>
        'named GoRoute has no builder, pageBuilder, or redirect presentation',
      _ => null,
    };
    constructions.add(
      _ResolvedGoRouteConstruction(
        relativePath: relativePath,
        line: lineInfo.getLocation(node.offset).lineNumber,
        routeType: routeType,
        kind: kind,
        inventorySafeConstructor: inventorySafeConstructor,
        routeId: routeId,
        renderKind: renderKind,
        expression: expression,
        problem: problem,
      ),
    );
  }
}

Map<String, Expression> _namedArguments(ArgumentList? argumentList) {
  final arguments = <String, Expression>{};
  if (argumentList == null) return arguments;
  for (final argument in argumentList.arguments) {
    if (argument is NamedArgument) {
      arguments[argument.name.lexeme] = argument.argumentExpression;
    }
  }
  return arguments;
}

InterfaceElement? _interfaceElementForType(DartType? type) {
  if (type is InterfaceType) return type.element;
  return null;
}

bool _isCanonicalGoRouteSpelling(String source) =>
    RegExp(r'(?:^|\.)GoRoute(?:<.*>)?$').hasMatch(source);

bool _isCanonicalMaterialPageRouteSpelling(String source) =>
    RegExp(r'(?:^|\.)MaterialPageRoute(?:<.*>)?$').hasMatch(source);

bool _isCanonicalGoRouterExecutable(Element? element) {
  if (element is! ExecutableElement) return false;
  final source = element.library.firstFragment.source.fullName.replaceAll(
    '\\',
    '/',
  );
  return canonicalRouterFiles.any((file) => source.endsWith('/$file'));
}

String? _routeIdFromNameExpression(Expression? expression) {
  if (expression == null) return null;
  return RegExp(
    r'^Routes\.([A-Za-z][A-Za-z0-9_]*)\.name$',
  ).firstMatch(expression.toSource())?.group(1);
}

String? _presentationNameForElement(Element element) {
  if (element is ConstructorElement) {
    final typeName = element.enclosingElement.name;
    final constructorName = element.name;
    if (constructorName == null ||
        constructorName.isEmpty ||
        constructorName == 'new') {
      return typeName;
    }
    return '$typeName.$constructorName';
  }
  if (element is ExecutableElement) {
    final enclosing = element.enclosingElement;
    if (enclosing is InterfaceElement) {
      return '${enclosing.displayName}.${element.displayName}';
    }
    return element.displayName;
  }
  return null;
}

final class _ReachTarget {
  const _ReachTarget({required this.file, required this.symbol, this.member});

  final String file;
  final String symbol;
  final String? member;

  DeclarationBinding? get declaration =>
      member == null ? DeclarationBinding(file: file, symbol: symbol) : null;

  @override
  bool operator ==(Object other) =>
      other is _ReachTarget &&
      other.file == file &&
      other.symbol == symbol &&
      other.member == member;

  @override
  int get hashCode => Object.hash(file, symbol, member);
}

_ReachTarget? _reachTargetForElement(Element original, String root) {
  final sourcePath = original.firstFragment.libraryFragment?.source.fullName;
  if (sourcePath == null) return null;
  if (!sourcePath.startsWith('$root/')) return null;
  final relativePath = sourcePath.substring(root.length + 1);
  if (!_isHandAuthoredPresentationSource(relativePath)) return null;

  final element = original.baseElement;
  if (element is ConstructorElement) {
    if (!_isPresentationInterface(element.enclosingElement)) return null;
    return _ReachTarget(
      file: relativePath,
      symbol:
          element.enclosingElement.name ?? element.enclosingElement.displayName,
    );
  }
  if (element is! ExecutableElement) return null;
  if (!_isPresentationType(element.returnType)) return null;
  final enclosing = element.enclosingElement;
  if (enclosing is InterfaceElement) {
    return _ReachTarget(
      file: relativePath,
      symbol: enclosing.name ?? enclosing.displayName,
      member: element.displayName,
    );
  }
  return _ReachTarget(file: relativePath, symbol: element.displayName);
}

bool _isPresentationType(DartType type) {
  if (type is InterfaceType) return _isPresentationInterface(type.element);
  return RegExp(
    r'\b(?:Widget|State|Page)(?:\b|<)',
  ).hasMatch(type.getDisplayString());
}

bool _isPresentationInterface(InterfaceElement element) {
  bool matches(InterfaceElement candidate) =>
      const <String>{'Widget', 'State', 'Page'}.contains(candidate.displayName);
  return matches(element) ||
      element.allSupertypes.any((type) => matches(type.element));
}

bool _isHandAuthoredPresentationSource(String relativePath) =>
    relativePath.endsWith('.dart') &&
    !relativePath.endsWith('.g.dart') &&
    !relativePath.endsWith('.freezed.dart') &&
    (relativePath.startsWith('lib/') ||
        isPagesSource(relativePath) ||
        relativePath.startsWith('packages/catch_ui/lib/') ||
        relativePath.startsWith('packages/platform/lib/') ||
        relativePath.startsWith('apps/host/lib/') ||
        relativePath.startsWith('apps/consumer/lib/') ||
        isContextPackageSource(relativePath));

/// Analyzer-resolved universal terminal proof used by the production layout
/// gate and its adversarial tests.
///
/// A registered owner must still instantiate its configured canonical family
/// directly somewhere in its reachable return tree. This proof only closes
/// the remaining branches that pass through typed production Widget adapters;
/// unresolved, external, cyclic, or mixed-family paths fail closed.
Future<bool> resolvedLayoutOwnerOnEveryBranch({
  required String root,
  required String relativePath,
  required String symbol,
  required Set<String> acceptedSignatures,
  Set<DeclarationBinding> acceptedOwnerBindings = const <DeclarationBinding>{},
}) async {
  final collection = _analysisContextCollection(root);
  return _ResolvedLayoutOwnerTerminalProof(
    root: root,
    collection: collection,
    acceptedSignatures: acceptedSignatures,
    acceptedOwnerBindings: acceptedOwnerBindings,
  ).everyTerminalUses(_ReachTarget(file: relativePath, symbol: symbol));
}

final class _ResolvedLayoutOwnerTerminalProof {
  _ResolvedLayoutOwnerTerminalProof({
    required this.root,
    required this.collection,
    required this.acceptedSignatures,
    required this.acceptedOwnerBindings,
  });

  final String root;
  final AnalysisContextCollection collection;
  final Set<String> acceptedSignatures;
  final Set<DeclarationBinding> acceptedOwnerBindings;
  final Map<String, Future<ResolvedUnitResult?>> _unitCache =
      <String, Future<ResolvedUnitResult?>>{};

  Future<bool> everyTerminalUses(_ReachTarget target) =>
      _targetEveryTerminalUses(target, visiting: <_ReachTarget>{});

  Future<bool> _targetEveryTerminalUses(
    _ReachTarget target, {
    required Set<_ReachTarget> visiting,
  }) async {
    if (target.declaration case final declaration?) {
      if (acceptedOwnerBindings.contains(declaration)) return true;
    }
    if (!visiting.add(target)) return false;
    try {
      final absolutePath = _fromRoot(root, target.file);
      final result = await (_unitCache[absolutePath] ??= _resolvedUnit(
        collection,
        absolutePath,
      ));
      if (result == null) return false;
      final declaration = _namedDeclaration(result.unit, target.symbol);
      if (declaration == null) return false;
      final graph = _LayoutOwnerTerminalGraph(declaration);
      final bodies = _targetBodies(declaration, target, graph);
      if (bodies.isEmpty) return false;
      final roots = <AstNode>[];
      for (final body in bodies) {
        graph._indexBody(body);
        roots.addAll(graph._returnRoots(body));
      }
      if (roots.isEmpty) return false;
      for (final terminal in roots) {
        if (!await _nodeEveryTerminalUses(
          terminal,
          graph: graph,
          visitingNodes: <AstNode>{},
          visitingTargets: visiting,
        )) {
          return false;
        }
      }
      return true;
    } finally {
      visiting.remove(target);
    }
  }

  List<FunctionBody> _targetBodies(
    CompilationUnitMember declaration,
    _ReachTarget target,
    _LayoutOwnerTerminalGraph graph,
  ) {
    if (declaration is FunctionDeclaration && target.member == null) {
      return <FunctionBody>[declaration.functionExpression.body];
    }
    if (declaration is! ClassDeclaration) return const <FunctionBody>[];
    if (target.member case final member?) {
      return switch (graph._executables[member]) {
        final FunctionBody body => <FunctionBody>[body],
        null => const <FunctionBody>[],
      };
    }
    if (graph._executables['build'] case final build?) {
      return <FunctionBody>[build];
    }
    if (graph._executables['createState'] case final createState?) {
      return <FunctionBody>[createState];
    }
    return const <FunctionBody>[];
  }

  Future<bool> _nodeEveryTerminalUses(
    AstNode node, {
    required _LayoutOwnerTerminalGraph graph,
    required Set<AstNode> visitingNodes,
    required Set<_ReachTarget> visitingTargets,
  }) async {
    if (!visitingNodes.add(node)) return false;
    try {
      if (node case final ParenthesizedExpression expression) {
        return await _nodeEveryTerminalUses(
          expression.expression,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
      }
      if (node case final AwaitExpression expression) {
        return await _nodeEveryTerminalUses(
          expression.expression,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
      }
      if (node case final AsExpression expression) {
        return await _nodeEveryTerminalUses(
          expression.expression,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
      }
      if (node case final PostfixExpression expression
          when expression.operator.lexeme == '!') {
        return await _nodeEveryTerminalUses(
          expression.operand,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
      }
      if (node case final ConditionalExpression expression) {
        return await _nodeEveryTerminalUses(
              expression.thenExpression,
              graph: graph,
              visitingNodes: visitingNodes,
              visitingTargets: visitingTargets,
            ) &&
            await _nodeEveryTerminalUses(
              expression.elseExpression,
              graph: graph,
              visitingNodes: visitingNodes,
              visitingTargets: visitingTargets,
            );
      }
      if (node case final SwitchExpression expression) {
        if (expression.cases.isEmpty) return false;
        for (final branch in expression.cases) {
          if (!await _nodeEveryTerminalUses(
            branch.expression,
            graph: graph,
            visitingNodes: visitingNodes,
            visitingTargets: visitingTargets,
          )) {
            return false;
          }
        }
        return true;
      }
      if (node case final SimpleIdentifier identifier) {
        final values = graph._values[identifier.name];
        if (values != null && values.isNotEmpty) {
          for (final value in values) {
            if (!await _nodeEveryTerminalUses(
              value,
              graph: graph,
              visitingNodes: visitingNodes,
              visitingTargets: visitingTargets,
            )) {
              return false;
            }
          }
          return true;
        }
        return await _resolvedExecutableEveryTerminalUses(
          identifier.element,
          visiting: visitingTargets,
        );
      }
      if (node case final InstanceCreationExpression creation) {
        final signature = _resolvedInstanceCreationSignature(creation);
        if (acceptedSignatures.contains(signature)) return true;
        // A registered same-family owner is accepted as built, before its
        // child or builder arguments are read as a transparent wrapper's.
        if (creation.constructorName.element case final element?) {
          final declaration = _reachTargetForElement(
            element,
            root,
          )?.declaration;
          if (declaration != null &&
              acceptedOwnerBindings.contains(declaration)) {
            return true;
          }
        }
        if (signature == 'Stack') {
          return await _resolvedStackEveryTerminalUses(
            creation.argumentList,
            graph: graph,
            visitingNodes: visitingNodes,
            visitingTargets: visitingTargets,
          );
        }
        final transparent = await _resolvedTransparentInvocationUses(
          signature,
          creation.argumentList,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
        if (transparent != null) return transparent;
        return await _resolvedExecutableEveryTerminalUses(
          creation.constructorName.element,
          visiting: visitingTargets,
        );
      }
      if (node case final MethodInvocation invocation) {
        final signature = _methodInvocationSignature(invocation);
        if (acceptedSignatures.contains(signature)) return true;
        if (signature == 'Stack') {
          return await _resolvedStackEveryTerminalUses(
            invocation.argumentList,
            graph: graph,
            visitingNodes: visitingNodes,
            visitingTargets: visitingTargets,
          );
        }
        if (invocation.target == null) {
          final helper = graph._executables[invocation.methodName.name];
          if (helper != null) {
            graph._indexBody(helper);
            final roots = graph._returnRoots(helper);
            if (roots.isEmpty) return false;
            for (final root in roots) {
              if (!await _nodeEveryTerminalUses(
                root,
                graph: graph,
                visitingNodes: visitingNodes,
                visitingTargets: visitingTargets,
              )) {
                return false;
              }
            }
            return true;
          }
        }
        final transparent = await _resolvedTransparentInvocationUses(
          signature,
          invocation.argumentList,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
        if (transparent != null) return transparent;
        return await _resolvedExecutableEveryTerminalUses(
          invocation.methodName.element,
          visiting: visitingTargets,
        );
      }
      if (node case final FunctionExpressionInvocation invocation) {
        return await _nodeEveryTerminalUses(
          invocation.function,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        );
      }
      if (node case final FunctionExpression function) {
        graph._indexBody(function.body);
        final roots = graph._returnRoots(function.body);
        if (roots.isEmpty) return false;
        for (final root in roots) {
          if (!await _nodeEveryTerminalUses(
            root,
            graph: graph,
            visitingNodes: visitingNodes,
            visitingTargets: visitingTargets,
          )) {
            return false;
          }
        }
        return true;
      }
      return false;
    } finally {
      visitingNodes.remove(node);
    }
  }

  Future<bool?> _resolvedTransparentInvocationUses(
    String signature,
    ArgumentList arguments, {
    required _LayoutOwnerTerminalGraph graph,
    required Set<AstNode> visitingNodes,
    required Set<_ReachTarget> visitingTargets,
  }) async {
    final named = arguments.arguments.whereType<NamedArgument>().toList();
    final builders = named
        .where(
          (argument) =>
              _widgetBuilderOwnerSignatures.contains(signature) &&
              _isWidgetBuilderArgumentName(argument.name.lexeme),
        )
        .map((argument) => argument.argumentExpression)
        .toList();
    if (builders.isNotEmpty) {
      for (final builder in builders) {
        if (!await _nodeEveryTerminalUses(
          builder,
          graph: graph,
          visitingNodes: visitingNodes,
          visitingTargets: visitingTargets,
        )) {
          return false;
        }
      }
      return true;
    }
    final content = named
        .where(
          (argument) =>
              _transparentWidgetArgumentNames.contains(argument.name.lexeme),
        )
        .map((argument) => argument.argumentExpression)
        .toList();
    if (content.isEmpty) return null;
    for (final child in content) {
      if (!await _nodeEveryTerminalUses(
        child,
        graph: graph,
        visitingNodes: visitingNodes,
        visitingTargets: visitingTargets,
      )) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _resolvedStackEveryTerminalUses(
    ArgumentList arguments, {
    required _LayoutOwnerTerminalGraph graph,
    required Set<AstNode> visitingNodes,
    required Set<_ReachTarget> visitingTargets,
  }) async {
    final children = _namedArgumentExpression(arguments, 'children');
    if (children is! ListLiteral || children.elements.isEmpty) return false;
    final first = children.elements.first;
    if (first is! Expression || _isResolvedPositionedOverlay(first)) {
      return false;
    }
    if (!await _nodeEveryTerminalUses(
      first,
      graph: graph,
      visitingNodes: visitingNodes,
      visitingTargets: visitingTargets,
    )) {
      return false;
    }
    return children.elements.skip(1).every(_resolvedStackElementIsOverlay);
  }

  bool _resolvedStackElementIsOverlay(CollectionElement element) {
    if (element is Expression) return _isResolvedPositionedOverlay(element);
    if (element is IfElement) {
      return _resolvedStackElementIsOverlay(element.thenElement) &&
          (element.elseElement == null ||
              _resolvedStackElementIsOverlay(element.elseElement!));
    }
    return false;
  }

  bool _isResolvedPositionedOverlay(Expression expression) {
    Expression current = expression;
    while (current is ParenthesizedExpression) {
      current = current.expression;
    }
    if (current is! InstanceCreationExpression) return false;
    final element = current.constructorName.element?.baseElement;
    if (element is ConstructorElement) {
      final name = element.enclosingElement.displayName;
      if (name == 'Positioned' || name == 'PositionedDirectional') return true;
    }
    return _isPositionedStackOverlay(current);
  }

  Future<bool> _resolvedExecutableEveryTerminalUses(
    Element? element, {
    required Set<_ReachTarget> visiting,
  }) async {
    if (element == null) return false;
    final target = _reachTargetForElement(element, root);
    if (target == null) return false;
    return _targetEveryTerminalUses(target, visiting: visiting);
  }
}

final class _PresentationReachabilityGraph {
  _PresentationReachabilityGraph({
    required this.root,
    required this.collection,
  });

  final String root;
  final AnalysisContextCollection collection;
  final Map<_ReachTarget, Set<_ReachTarget>> _dependencyCache =
      <_ReachTarget, Set<_ReachTarget>>{};
  final Map<String, Future<ResolvedUnitResult?>> _unitCache =
      <String, Future<ResolvedUnitResult?>>{};

  Future<Set<DeclarationBinding>> reachableDeclarations(
    Set<_ReachTarget> roots,
  ) async {
    final queue = <_ReachTarget>[...roots];
    final visited = <_ReachTarget>{};
    final declarations = <DeclarationBinding>{};
    while (queue.isNotEmpty) {
      final target = queue.removeLast();
      if (!visited.add(target)) continue;
      if (target.declaration case final declaration?) {
        declarations.add(declaration);
      }
      if (visited.length > 2000) {
        throw StateError(
          'Presentation reachability exceeded 2000 declarations from ${roots.map((root) => root.symbol).join(', ')}.',
        );
      }
      final dependencies = await _dependencies(target);
      queue.addAll(
        dependencies.where((dependency) => !visited.contains(dependency)),
      );
    }
    return declarations;
  }

  Future<Set<_ReachTarget>> _dependencies(_ReachTarget target) async {
    final cached = _dependencyCache[target];
    if (cached != null) return cached;
    final absolutePath = _fromRoot(root, target.file);
    final result = await (_unitCache[absolutePath] ??= _resolvedUnit(
      collection,
      absolutePath,
    ));
    if (result == null) return _dependencyCache[target] = <_ReachTarget>{};
    final declaration = _namedDeclaration(result.unit, target.symbol);
    if (declaration == null) {
      return _dependencyCache[target] = <_ReachTarget>{};
    }

    final nodes = <AstNode>[];
    if (declaration is FunctionDeclaration && target.member == null) {
      nodes.add(declaration.functionExpression.body);
    } else if (declaration is ClassDeclaration) {
      if (target.member == null) {
        for (final member in declaration.body.members) {
          if (member is ConstructorDeclaration) {
            nodes.add(member);
          }
        }
        if (_isFrameworkBuiltClass(declaration)) {
          for (final member
              in declaration.body.members.whereType<MethodDeclaration>()) {
            if (member.name.lexeme == 'createState' ||
                member.name.lexeme == 'build') {
              nodes.add(member);
            }
          }
        }
      } else {
        for (final member
            in declaration.body.members.whereType<MethodDeclaration>()) {
          if (member.name.lexeme == target.member) nodes.add(member);
        }
      }
    }

    final dependencies = <_ReachTarget>{};
    for (final node in nodes) {
      final visitor = _ReferencedExecutableVisitor(root);
      node.accept(visitor);
      dependencies.addAll(
        visitor.elements
            .map((element) => _reachTargetForElement(element, root))
            .whereType<_ReachTarget>(),
      );
    }
    return _dependencyCache[target] = dependencies;
  }
}

bool _isFrameworkBuiltClass(ClassDeclaration declaration) {
  final supertype = declaration.extendsClause?.superclass.toSource() ?? '';
  return RegExp(r'(?:Widget|State)(?:<[^>]+>)?$').hasMatch(supertype);
}

final class _ReferencedExecutableVisitor extends RecursiveAstVisitor<void> {
  _ReferencedExecutableVisitor(this.root);

  final String root;
  final Set<Element> elements = <Element>{};

  void _add(Element? element) {
    if (element == null) return;
    if (_reachTargetForElement(element, root) != null) elements.add(element);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _add(node.constructorName.element);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _add(node.methodName.element);
    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    _add(node.element);
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element is ExecutableElement) _add(node.element);
    super.visitSimpleIdentifier(node);
  }
}

final class LayoutOwnerInstantiation {
  const LayoutOwnerInstantiation({required this.signature});

  final String signature;
}

/// Every full-bleed frame in a declaration, callbacks included.
final class _FullBleedVisitor extends RecursiveAstVisitor<void> {
  final List<AstNode> nodes = <AstNode>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (_resolvedInstanceCreationSignature(node) ==
        _fullBleedScreenExpression) {
      nodes.add(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_methodInvocationSignature(node) == _fullBleedScreenExpression) {
      nodes.add(node);
    }
    super.visitMethodInvocation(node);
  }
}

final class _LayoutOwnerInstantiationVisitor extends RecursiveAstVisitor<void> {
  final List<LayoutOwnerInstantiation> instantiations =
      <LayoutOwnerInstantiation>[];

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.argumentExpression case final FunctionExpression callback) {
      if (_isWidgetBuilderArgument(node)) {
        callback.body.accept(this);
      }
      return;
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Positional and behavior callbacks cannot supply the rendered screen
    // terminal. Widget-builder callbacks are visited by visitNamedArgument.
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    instantiations.add(
      LayoutOwnerInstantiation(signature: _instanceCreationSignature(node)),
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    instantiations.add(
      LayoutOwnerInstantiation(signature: _methodInvocationSignature(node)),
    );
    super.visitMethodInvocation(node);
  }
}

bool _isFlutterMaterialPageRouteInterface(InterfaceElement element) =>
    _isFlutterFrameworkInterface(
      element,
      name: 'MaterialPageRoute',
      sourceSuffixes: const [
        'flutter/src/material/page.dart',
        'material_ui/src/page.dart',
      ],
    );

bool _isFlutterPageRouteInterface(InterfaceElement element) =>
    _isFlutterFrameworkInterface(
      element,
      name: 'PageRoute',
      sourceSuffixes: const ['flutter/src/widgets/pages.dart'],
    );

bool _isFlutterPageRouteSubtype(InterfaceElement element) =>
    _isFlutterPageRouteInterface(element) ||
    element.allSupertypes.any(
      (type) => _isFlutterPageRouteInterface(type.element),
    );

bool _isGoRouteInterface(InterfaceElement element) {
  if (element.displayName != 'GoRoute') return false;
  final source = element.library.firstFragment.source;
  final uri = source.uri.toString();
  final fullName = source.fullName.replaceAll('\\', '/');
  return uri == 'package:go_router/src/route.dart' ||
      fullName.endsWith('/go_router/lib/src/route.dart') ||
      RegExp(r'/go_router-[^/]+/lib/src/route\.dart$').hasMatch(fullName);
}

bool _isGoRouteSubtype(InterfaceElement element) =>
    _isGoRouteInterface(element) ||
    element.allSupertypes.any((type) => _isGoRouteInterface(type.element));

bool _isFlutterScaffoldInterface(InterfaceElement element) =>
    _isFlutterFrameworkInterface(
      element,
      name: 'Scaffold',
      sourceSuffixes: const [
        'flutter/src/material/scaffold.dart',
        'material_ui/src/scaffold.dart',
      ],
    );

// Material classes come from the SDK copy or, from Flutter 3.50, from the
// material_ui package; both are the framework's own.
bool _isFlutterFrameworkInterface(
  InterfaceElement element, {
  required String name,
  required List<String> sourceSuffixes,
}) {
  if (element.displayName != name) return false;
  final source = element.library.firstFragment.source;
  final uri = source.uri.toString();
  final fullName = source.fullName.replaceAll('\\', '/');
  return sourceSuffixes.any(
    (suffix) => uri.endsWith(suffix) || fullName.endsWith(suffix),
  );
}

bool _isFlutterScaffoldSubtype(InterfaceElement element) =>
    _isFlutterScaffoldInterface(element) ||
    element.allSupertypes.any(
      (type) => _isFlutterScaffoldInterface(type.element),
    );

bool _isFlutterScaffoldType(DartType? type) =>
    type is InterfaceType && _isFlutterScaffoldSubtype(type.element);

enum _ScaffoldFindingKind {
  construction,
  subclass,
  typeAlias,
  constructorAlias,
}

final class _ResolvedScaffoldFinding {
  const _ResolvedScaffoldFinding({
    required this.node,
    required this.kind,
    required this.isExactScaffold,
    required this.description,
  });

  final AstNode node;
  final _ScaffoldFindingKind kind;
  final bool isExactScaffold;
  final String description;
}

final class _ResolvedScaffoldOwnershipVisitor
    extends RecursiveAstVisitor<void> {
  final List<_ResolvedScaffoldFinding> findings = <_ResolvedScaffoldFinding>[];
  final Set<String> _keys = <String>{};

  void _add({
    required AstNode node,
    required _ScaffoldFindingKind kind,
    required bool isExactScaffold,
    required String description,
  }) {
    if (!_keys.add('${kind.name}:${node.offset}:${node.end}')) return;
    findings.add(
      _ResolvedScaffoldFinding(
        node: node,
        kind: kind,
        isExactScaffold: isExactScaffold,
        description: description,
      ),
    );
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element != null &&
        !_isFlutterScaffoldInterface(element) &&
        _isFlutterScaffoldSubtype(element)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.subclass,
        isExactScaffold: false,
        description:
            'class ${element.displayName} directly or indirectly subclasses Flutter Scaffold',
      );
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitGenericTypeAlias(GenericTypeAlias node) {
    final element = node.declaredFragment?.element;
    final aliasedType = element is TypeAliasElement
        ? element.aliasedType
        : null;
    if (_isFlutterScaffoldType(aliasedType)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.typeAlias,
        isExactScaffold:
            aliasedType is InterfaceType &&
            _isFlutterScaffoldInterface(aliasedType.element),
        description: 'type alias resolves to Flutter Scaffold or its subclass',
      );
    }
    super.visitGenericTypeAlias(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement &&
        _isFlutterScaffoldSubtype(constructor.enclosingElement)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.constructorAlias,
        isExactScaffold: _isFlutterScaffoldInterface(
          constructor.enclosingElement,
        ),
        description:
            'constructor tear-off resolves to Flutter Scaffold or its subclass',
      );
    }
    super.visitConstructorReference(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.staticType;
    if (_isFlutterScaffoldType(type)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.construction,
        isExactScaffold:
            type is InterfaceType && _isFlutterScaffoldInterface(type.element),
        description:
            'construction resolves to Flutter Scaffold or its subclass',
      );
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final type = node.staticType;
    if (_isFlutterScaffoldType(type)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.construction,
        isExactScaffold:
            type is InterfaceType && _isFlutterScaffoldInterface(type.element),
        description:
            'constructor alias invocation resolves to Flutter Scaffold or its subclass',
      );
    }
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final type = node.staticType;
    if (_isFlutterScaffoldType(type)) {
      _add(
        node: node,
        kind: _ScaffoldFindingKind.construction,
        isExactScaffold:
            type is InterfaceType && _isFlutterScaffoldInterface(type.element),
        description:
            'factory invocation resolves to Flutter Scaffold or its subclass',
      );
    }
    super.visitMethodInvocation(node);
  }
}

final class _RawScaffoldVisitor extends RecursiveAstVisitor<void> {
  final List<AstNode> nodes = <AstNode>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.toSource();
    if (typeName == 'Scaffold' || typeName.endsWith('.Scaffold')) {
      nodes.add(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'Scaffold') nodes.add(node);
    super.visitMethodInvocation(node);
  }
}
