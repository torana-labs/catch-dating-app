import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';

import 'check_ui_composition_contracts.dart' show analysisDartSdkPath;

/// Raw reads of a Riverpod `AsyncValue` while composing state.
///
/// `AsyncValue.value` is null while a read loads and after it fails with no
/// earlier data, so composition code that reads it renders "not loaded" and
/// "failed" as "nothing here". Composition code converts each read with
/// `catchAsyncStateFromAsyncValue` (or switches on the `AsyncValue`) and
/// decides loading, failure and absence explicitly. A composition read is one
/// inside a `build` method or a `@riverpod` function, or any read of
/// `ref.watch(...)`, which only composes wherever the helper holding it sits.
/// None is allowed. Reads in actions and mutation methods are counted, not
/// refused: a value read once is often correct there.
///
/// `ref.read(streamProvider.future)` is refused everywhere. It does not listen,
/// so a stream nobody else watches is disposed while it loads and the read
/// fails. `ref.readFirstValue` holds a listener until the value arrives.
const _scanRoots = <String>[
  'lib',
  'apps/consumer/lib',
  'apps/host/lib',
  'packages',
];

/// The adapter and boundaries that translate snapshots are the allowed readers.
const _ownerPaths = <String>{
  'packages/platform/lib/riverpod_ui/catch_async_value_adapter.dart',
  'packages/platform/lib/riverpod_ui/catch_async_boundary.dart',
  'packages/platform/lib/riverpod_ui/catch_async_boundary_builders.dart',
  'packages/platform/lib/riverpod_ui/catch_async_boundary_policy.dart',
};

const _rawReads = <String>{'value', 'asData', 'requireValue'};

enum ReadKind { composition, action, unheldStream }

class AsyncValueRead {
  const AsyncValueRead(
    this.path,
    this.line,
    this.member,
    this.kind,
    this.source,
  );

  final String path;
  final int line;
  final String member;
  final ReadKind kind;
  final String source;

  Map<String, Object> toJson() => {
    'path': path,
    'line': line,
    'member': member,
    'kind': kind.name,
    'source': source,
  };
}

Future<void> main(List<String> arguments) async {
  const usage =
      'Usage: dart run tool/architecture/check_async_value_reads.dart '
      '[--check] [--list] [--json]';
  final known = {'--check', '--list', '--json'};
  final unknown = arguments.where((a) => !known.contains(a)).toList();
  if (unknown.isNotEmpty || arguments.contains('--help')) {
    stderr.writeln(usage);
    exit(unknown.isEmpty ? 0 : 2);
  }
  final root = Directory.current.path;
  final reads = await scanAsyncValueReads(root);
  final composed = compositionReads(reads);

  if (arguments.contains('--json')) {
    stdout.writeln(
      const JsonEncoder.withIndent(
        '  ',
      ).convert([for (final read in reads) read.toJson()]),
    );
    return;
  }
  final unheld = [
    for (final read in reads)
      if (read.kind == ReadKind.unheldStream) read,
  ];
  final actions = reads.length - composed.length - unheld.length;
  stdout.writeln(
    'AsyncValue reads: ${composed.length} composition read(s), '
    '$actions action read(s), ${unheld.length} unheld stream read(s).',
  );
  if (composed.isEmpty && unheld.isEmpty) {
    stdout.writeln('Async value read check passed.');
    return;
  }
  for (final read in [...composed, ...unheld]) {
    stdout.writeln(
      '- ${read.path}:${read.line} .${read.member}  ${read.source}',
    );
  }
  if (arguments.contains('--check')) {
    stdout.writeln('Async value read check failed.');
    if (composed.isNotEmpty) {
      stdout.writeln(
        'Convert each composed read with catchAsyncStateFromAsyncValue and '
        'decide loading and failure explicitly (docs/app_architecture.md, '
        '"Composing several reads").',
      );
    }
    if (unheld.isNotEmpty) {
      stdout.writeln(
        'Read a stream once with ref.readFirstValue(provider.future), which '
        'holds it until its value arrives (docs/app_architecture.md, "Reading '
        'a stream once").',
      );
    }
    exit(1);
  }
}

List<AsyncValueRead> compositionReads(Iterable<AsyncValueRead> reads) => [
  for (final read in reads)
    if (read.kind == ReadKind.composition) read,
];

Future<List<AsyncValueRead>> scanAsyncValueReads(
  String root, {
  Iterable<String>? onlyPaths,
}) async {
  final files =
      onlyPaths?.toList() ??
      [
        for (final scanRoot in _scanRoots)
          if (Directory('$root/$scanRoot').existsSync())
            ...Directory('$root/$scanRoot')
                .listSync(recursive: true)
                .whereType<File>()
                .map((f) => f.path.substring(root.length + 1))
                .where(_isScannedSource),
      ];
  files.sort();
  final collection = AnalysisContextCollection(
    includedPaths: [
      root,
      for (final nested in const ['apps/consumer', 'apps/host'])
        if (Directory('$root/$nested').existsSync()) '$root/$nested',
      // Packages the root context excludes resolve in their own context.
      if (Directory('$root/packages').existsSync())
        for (final package in Directory('$root/packages').listSync())
          if (package is Directory &&
              File('${package.path}/pubspec.yaml').existsSync())
            package.path,
    ],
    sdkPath: analysisDartSdkPath(),
  );
  final reads = <AsyncValueRead>[];
  for (final relative in files) {
    final absolute = '$root/$relative';
    final result = await collection
        .contextFor(absolute)
        .currentSession
        .getResolvedUnit(absolute);
    if (result is! ResolvedUnitResult) continue;
    final visitor = _AsyncValueReadVisitor(relative, result);
    result.unit.accept(visitor);
    reads.addAll(visitor.reads);
  }
  return reads;
}

bool _isScannedSource(String path) {
  if (!path.endsWith('.dart')) return false;
  if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) return false;
  if (_ownerPaths.contains(path)) return false;
  if (path.startsWith('packages/')) {
    // Package sources only: tests, tools and examples are not app code.
    final parts = path.split('/');
    if (parts.length < 3 || parts[2] != 'lib') return false;
    if (parts[1] == 'catch_ui_lints') return false;
  }
  return !path.contains('/generated/');
}

class _AsyncValueReadVisitor extends RecursiveAstVisitor<void> {
  _AsyncValueReadVisitor(this.path, this.result);

  final String path;
  final ResolvedUnitResult result;
  final reads = <AsyncValueRead>[];

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _check(node, node.realTarget, node.propertyName.name);
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _check(node, node.prefix, node.identifier.name);
    super.visitPrefixedIdentifier(node);
  }

  /// `ref.read(streamProvider.future)`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    if (node.methodName.name != 'read') return;
    final argument = node.argumentList.arguments.firstOrNull;
    final (Expression? provider, String? member) = switch (argument) {
      PropertyAccess() => (argument.realTarget, argument.propertyName.name),
      PrefixedIdentifier() => (argument.prefix, argument.identifier.name),
      _ => (null, null),
    };
    if (member != 'future' || !isStreamProviderType(provider?.staticType)) {
      return;
    }
    _add(node, 'future', ReadKind.unheldStream);
  }

  void _check(AstNode node, Expression target, String member) {
    if (!_rawReads.contains(member)) return;
    final type = target.staticType;
    if (!isAsyncValueType(type)) return;
    // AsyncData always holds its value; the risky step is the read that
    // produced it, such as `.asData`.
    if (type is InterfaceType && type.element.name == 'AsyncData') return;
    _add(
      node,
      member,
      _isRefWatch(target) ? ReadKind.composition : readKind(node),
    );
  }

  void _add(AstNode node, String member, ReadKind kind) {
    final line = result.lineInfo.getLocation(node.offset).lineNumber;
    var source = node.toSource();
    if (source.length > 100) source = '${source.substring(0, 97)}...';
    reads.add(AsyncValueRead(path, line, member, kind, source));
  }
}

/// `ref.watch(...)` itself: watching is composing, in a helper too.
bool _isRefWatch(Expression target) =>
    target is MethodInvocation && target.methodName.name == 'watch';

/// Whether [type] is Riverpod's `AsyncValue` or one of its subclasses.
bool isAsyncValueType(DartType? type) => _isRiverpodType(type, {'AsyncValue'});

/// Whether [type] is a provider fed by a stream, generated or written by hand.
bool isStreamProviderType(DartType? type) => _isRiverpodType(type, {
  r'$StreamProvider',
  r'$StreamNotifierProvider',
  'StreamProvider',
  'StreamNotifierProvider',
});

bool _isRiverpodType(DartType? type, Set<String> names) {
  if (type is! InterfaceType) return false;
  for (final candidate in [type, ...type.allSupertypes]) {
    final element = candidate.element;
    final uri = element.library.uri.toString();
    if (names.contains(element.name) &&
        (uri.startsWith('package:riverpod/') ||
            uri.startsWith('package:flutter_riverpod/'))) {
      return true;
    }
  }
  return false;
}

/// A composition read sits in a `build` method or a `@riverpod` function,
/// closures included, unless the closure runs on an event: a listener passed
/// to `listen`, `listenManual` or `listenSelf`, or a handler passed as an
/// `on…` argument such as `onPressed`. Anything else is an action.
ReadKind readKind(AstNode node) {
  for (AstNode? cursor = node.parent; cursor != null; cursor = cursor.parent) {
    if (cursor is FunctionExpression && _runsOnEvent(cursor)) {
      return ReadKind.action;
    }
    if (cursor is MethodDeclaration) {
      return cursor.name.lexeme == 'build'
          ? ReadKind.composition
          : ReadKind.action;
    }
    if (cursor is FunctionDeclaration && cursor.parent is CompilationUnit) {
      final annotated = cursor.metadata.any(
        (m) => m.name.name == 'riverpod' || m.name.name == 'Riverpod',
      );
      return annotated ? ReadKind.composition : ReadKind.action;
    }
  }
  return ReadKind.action;
}

const _listeners = {'listen', 'listenManual', 'listenSelf'};

bool _runsOnEvent(FunctionExpression closure) {
  final parent = closure.parent;
  if (parent is NamedArgument) {
    final name = parent.name.lexeme;
    return name.length > 2 &&
        name.startsWith('on') &&
        name[2] == name[2].toUpperCase();
  }
  if (parent is ArgumentList) {
    final invocation = parent.parent;
    return invocation is MethodInvocation &&
        _listeners.contains(invocation.methodName.name);
  }
  return false;
}
