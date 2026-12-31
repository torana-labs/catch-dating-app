import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

/// Finds Dart code neither app can reach.
///
/// It starts at each app's `main` and follows every use through `lib/` of the
/// apps and packages. Tests, the widget gallery and samples are not followed,
/// so code only they use is unused. A constructor nobody calls and a widget's
/// field nobody reads are listed too, even when their class is used.
///
/// Say why unreached code stays, in its doc comment:
///   @internal why      a door its own tests need (or `@visibleForTesting`)
///   @public who        another tool or surface loads it
///   @feature id        built and not on yet; the id is in
///                      tool/firebase/feature_states.json
Future<void> main(List<String> args) async {
  final repoRoot = Directory.current.path;
  final result = await findUnusedDart(repoRoot);
  for (final finding in result.unused) {
    stdout.writeln(finding);
  }
  stdout.writeln(
    '${result.unused.length} unused of ${result.total} declarations '
    'in ${result.files} files.',
  );
  if (args.contains('--check') && result.unused.isNotEmpty) exitCode = 1;
}

typedef UnusedDart = ({List<UnusedDeclaration> unused, int total, int files});

/// One declaration no app reaches.
final class UnusedDeclaration {
  const UnusedDeclaration({
    required this.path,
    required this.line,
    required this.name,
    required this.length,
  });

  final String path;
  final int line;
  final String name;

  /// Lines the declaration covers.
  final int length;

  @override
  String toString() => '$path:$line $name ($length)';
}

final class _Node {
  _Node(this.id, this.declaration);

  final String id;

  /// Null for code that is never reported: generated files.
  final UnusedDeclaration? declaration;
  final uses = <String>{};
  var isRoot = false;
}

Future<UnusedDart> findUnusedDart(String repoRoot, {String? sdkPath}) async {
  final libs = [
    for (final group in ['apps', 'packages'])
      for (final entry in Directory('$repoRoot/$group').listSync())
        if (File('${entry.path}/pubspec.yaml').existsSync() &&
            Directory('${entry.path}/lib').existsSync() &&
            !_toolingPackages.contains(entry.path.split('/').last))
          '${entry.path}/lib',
  ];
  final collection = AnalysisContextCollection(
    includedPaths: libs,
    sdkPath: sdkPath,
  );
  final nodes = <String, _Node>{};
  final platformLibraries = <String>{};
  var files = 0;
  // Every file, generated ones too: analysis options leave those out.
  for (final lib in libs) {
    final paths = [
      for (final entry in Directory(lib).listSync(recursive: true))
        if (entry is File && entry.path.endsWith('.dart')) entry.path,
    ];
    final units = await Future.wait([
      for (final path in paths)
        collection.contextFor(lib).currentSession.getResolvedUnit(path),
    ]);
    for (final unit in units.whereType<ResolvedUnitResult>()) {
      files++;
      _Collector(unit, repoRoot, nodes, platformLibraries).collect();
    }
  }
  final reached = <String>{};
  final queue = [
    for (final node in nodes.values)
      if (node.isRoot || platformLibraries.contains(node.id.split('#').first))
        node.id,
  ];
  while (queue.isNotEmpty) {
    final id = queue.removeLast();
    if (!reached.add(id)) continue;
    queue.addAll(nodes[id]?.uses ?? const {});
  }
  final unused =
      <UnusedDeclaration>[
        for (final node in nodes.values)
          if (node.declaration case final declaration?
              when !reached.contains(node.id) &&
                  !_insideUnused(node.id, nodes, reached))
            declaration,
      ]..sort((a, b) {
        final byPath = a.path.compareTo(b.path);
        return byPath != 0 ? byPath : a.line.compareTo(b.line);
      });
  return (
    unused: unused,
    total: nodes.values.where((node) => node.declaration != null).length,
    files: files,
  );
}

const _toolingPackages = {'catch_test_support', 'catch_ui_lints'};

/// A member of a type that is itself unused is not listed again.
bool _insideUnused(String id, Map<String, _Node> nodes, Set<String> reached) {
  final dot = id.indexOf('.', id.indexOf('#'));
  if (dot < 0) return false;
  final owner = id.substring(0, dot);
  return nodes[owner]?.declaration != null && !reached.contains(owner);
}

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.contains('/generated/');

final _keptReason = RegExp(r'@(?:internal|public|feature)\s+\S');

/// The declaration an element belongs to: a top-level one, or a member.
String? _idOf(Element? element) {
  if (element == null) return null;
  var current = element.baseElement;
  if (current is PropertyAccessorElement) current = current.variable;
  while (true) {
    final parent = current.enclosingElement;
    if (parent == null) return null;
    if (parent is LibraryElement) {
      return '${parent.uri}#${current.name ?? current.hashCode}';
    }
    if (parent is InstanceElement) {
      final library = parent.library.uri;
      final owner = '$library#${parent.name ?? '-'}';
      return '$owner.${current.name}';
    }
    current = parent;
  }
}

final class _Collector extends RecursiveAstVisitor<void> {
  _Collector(this.unit, this.repoRoot, this.nodes, this.platformLibraries);

  final ResolvedUnitResult unit;
  final String repoRoot;
  final Map<String, _Node> nodes;

  /// Libraries a conditional import names.
  final Set<String> platformLibraries;
  late _Node current;

  late final generated =
      _isGenerated(unit.path) || unit.content.startsWith('// AUTO-GENERATED');

  void collect() {
    for (final directive in unit.unit.directives) {
      // A conditional import names the file only one platform loads.
      if (directive is NamespaceDirective) {
        for (final configuration in directive.configurations) {
          if (configuration.resolvedUri case DirectiveUriWithSource(
            :final source,
          )) {
            platformLibraries.add('${source.uri}');
          }
        }
      }
    }
    for (final declaration in unit.unit.declarations) {
      switch (declaration) {
        case TopLevelVariableDeclaration(:final variables):
          for (final variable in variables.variables) {
            _enter(variable.declaredFragment?.element, declaration, variable);
            variables.type?.accept(this);
          }
        case FunctionDeclaration():
          _enter(declaration.declaredFragment?.element, declaration);
        case ClassDeclaration(:final body):
          _type(declaration, body is BlockClassBody ? body.members : const []);
        case MixinDeclaration(:final body):
          _type(declaration, body.members);
        case EnumDeclaration(:final body):
          _type(declaration, body.members);
        case ExtensionDeclaration(:final body):
          _type(declaration, body.members);
        case ExtensionTypeDeclaration(:final body):
          _type(declaration, body is BlockClassBody ? body.members : const []);
        default:
          _enter(declaration.declaredFragment?.element, declaration);
      }
    }
  }

  _Node _node(String id, AnnotatedNode? declaration) {
    final known = nodes[id];
    if (known != null && (declaration == null || known.declaration != null)) {
      return known;
    }
    final node = _Node(
      id,
      declaration == null || generated
          ? null
          : UnusedDeclaration(
              path: unit.path.substring(repoRoot.length + 1),
              line: unit.lineInfo
                  .getLocation(
                    declaration.firstTokenAfterCommentAndMetadata.offset,
                  )
                  .lineNumber,
              name: id.substring(id.indexOf('#') + 1),
              length:
                  unit.lineInfo.getLocation(declaration.end).lineNumber -
                  unit.lineInfo.getLocation(declaration.offset).lineNumber +
                  1,
            ),
    );
    if (known != null) {
      node.uses.addAll(known.uses);
      node.isRoot = known.isRoot;
    }
    return nodes[id] = node;
  }

  _Node _enter(Element? element, AnnotatedNode declaration, [AstNode? visit]) {
    final id = _idOf(element) ?? '${unit.uri}#?${declaration.offset}';
    current = _node(id, declaration);
    current.isRoot |= _isKept(declaration) || id.endsWith('#main');
    (visit ?? declaration).accept(this);
    return current;
  }

  bool _isKept(AnnotatedNode node) {
    final comment = node.documentationComment?.tokens
        .map((token) => token.lexeme)
        .join('\n');
    return comment != null && _keptReason.hasMatch(comment) ||
        node.metadata.any(
          (note) =>
              note.name.name == 'visibleForTesting' ||
              note.name.name == 'pragma',
        );
  }

  void _type(CompilationUnitMember declaration, List<ClassMember> members) {
    final element = declaration.declaredFragment?.element;
    final id = _idOf(element) ?? '${unit.uri}#?${declaration.offset}';
    final type = _node(id, declaration);
    type.isRoot |= _isKept(declaration);
    final own = <(ClassMember, Element?, AstNode)>[];
    for (final member in members) {
      switch (member) {
        case MethodDeclaration():
          final method = member.declaredFragment?.element;
          if (member.metadata.any((note) => note.name.name == 'override')) {
            _overrides(method);
          } else {
            own.add((member, method, member));
          }
        case FieldDeclaration(:final isStatic, :final metadata)
            when isStatic ||
                // A field that implements a getter lives with its class.
                _isDrawn(element) &&
                    !metadata.any((note) => note.name.name == 'override'):
          for (final field in member.fields.variables) {
            own.add((member, field.declaredFragment?.element, field));
          }
        case ConstructorDeclaration() when !_closesTheClass(member):
          own.add((member, member.declaredFragment?.element, member));
        default:
      }
    }
    own.removeWhere((entry) => _isCalledByGeneratedCode(entry.$1, declaration));
    final separate = {for (final (member, _, _) in own) member};
    current = type;
    if (element is InterfaceElement) _mixedIn(element);
    // A class that writes no constructor calls its parent's.
    if (element is InterfaceElement) {
      for (final constructor in element.constructors) {
        if (constructor.isOriginImplicitDefault) {
          _use(constructor.superConstructor);
        }
      }
    }
    for (final child in declaration.childEntities.whereType<AstNode>()) {
      _visitExcept(child, separate);
    }
    for (final (member, memberElement, visit) in own) {
      final node = _enter(memberElement, member, visit);
      node.uses.add(id);
      if (member is FieldDeclaration) member.fields.type?.accept(this);
      if (memberElement case ConstructorElement(:final superConstructor?)) {
        _use(superConstructor);
      }
      // Generated classes are one piece; their parts are not looked at alone.
      if (generated) type.uses.add(node.id);
      if (type.isRoot) node.isRoot = true;
    }
  }

  /// An override lives and dies with its class; calling it calls what it
  /// overrides.
  void _overrides(ExecutableElement? method) {
    final owner = method?.enclosingElement;
    final id = _idOf(method);
    final name = method == null ? null : Name.forElement(method);
    if (owner is! InterfaceElement || id == null || name == null) return;
    final node = _node(id, null);
    for (final overridden in owner.getOverridden(name) ?? const []) {
      if (_idOf(overridden) case final base?) node.uses.add(base);
    }
  }

  /// A mixin's member can be how a class keeps the promise of an interface,
  /// with no @override to say so; it lives with that class.
  void _mixedIn(InterfaceElement owner) {
    for (final mixin in owner.mixins) {
      final members = [
        ...mixin.element.methods,
        ...mixin.element.getters,
        ...mixin.element.setters,
      ];
      for (final member in members) {
        final name = Name.forElement(member);
        if (name == null) continue;
        final promised = owner.getOverridden(name) ?? const [];
        if (promised.any((base) => base.enclosingElement != mixin.element)) {
          _use(member);
        }
      }
    }
  }

  void _visitExcept(AstNode node, Set<ClassMember> skipped) {
    if (node is ClassBody || node is EnumBody) {
      for (final child in node.childEntities.whereType<AstNode>()) {
        if (!skipped.contains(child)) child.accept(this);
      }
    } else {
      node.accept(this);
    }
  }

  /// A widget's fields are what callers hand it, so each must be read. A data
  /// class also mirrors fields the server sends that no screen shows.
  bool _isDrawn(Element? element) =>
      element is InterfaceElement &&
      element.allSupertypes.any(
        (type) => const {
          'Widget',
          'State',
          'RenderObject',
        }.contains(type.element.name),
      );

  /// Freezed turns each redirecting factory into a class, and a generated part
  /// calls `fromJson`; neither call is written in the source.
  bool _isCalledByGeneratedCode(ClassMember member, Declaration owner) {
    if (member is! ConstructorDeclaration) return false;
    final notes = {
      for (final note in owner.metadata) note.name.name.toLowerCase(),
    };
    final frozen = notes.contains('freezed');
    return frozen && member.redirectedConstructor != null ||
        (frozen || notes.contains('jsonserializable')) &&
            member.name?.lexeme == 'fromJson';
  }

  /// `const Name._();` only stops others from making one.
  bool _closesTheClass(ConstructorDeclaration constructor) =>
      constructor.name?.lexeme == '_' &&
      constructor.parameters.parameters.isEmpty;

  void _use(Element? element) {
    if (element case ConstructorElement(:final enclosingElement)) {
      final owner = _idOf(enclosingElement);
      if (owner != null) current.uses.add(owner);
    }
    final id = _idOf(element);
    if (id != null && id != current.id) current.uses.add(id);
  }

  @override
  void visitComment(Comment node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext()) _use(node.element);
  }

  @override
  void visitNamedType(NamedType node) {
    _use(node.element);
    super.visitNamedType(node);
  }

  @override
  void visitConstructorName(ConstructorName node) {
    _use(node.element);
    super.visitConstructorName(node);
  }

  @override
  void visitAnnotation(Annotation node) {
    _use(node.element);
    super.visitAnnotation(node);
  }

  @override
  void visitEnumConstantDeclaration(EnumConstantDeclaration node) {
    _use(node.constructorElement);
    super.visitEnumConstantDeclaration(node);
  }

  @override
  void visitRedirectingConstructorInvocation(
    RedirectingConstructorInvocation node,
  ) {
    _use(node.element);
    super.visitRedirectingConstructorInvocation(node);
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    _use(node.element);
    super.visitSuperConstructorInvocation(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _use(node.element);
    _use(node.readElement);
    _use(node.writeElement);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    _use(node.element);
    super.visitBinaryExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    _use(node.element);
    _use(node.readElement);
    _use(node.writeElement);
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    _use(node.element);
    _use(node.readElement);
    _use(node.writeElement);
    super.visitPostfixExpression(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    _use(node.element);
    super.visitIndexExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    _use(node.element);
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitImplicitCallReference(ImplicitCallReference node) {
    _use(node.element);
    super.visitImplicitCallReference(node);
  }

  @override
  void visitPatternField(PatternField node) {
    _use(node.element);
    super.visitPatternField(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _use(node.element);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitPartOfDirective(PartOfDirective node) {}
}
