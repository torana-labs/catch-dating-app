import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Counts where the kit breaks its own rules, against the limits in
/// `tool/design/kit_rules.json`:
///
///   color    a colour written as a number or taken from Flutter's list
///   size     a size or a space written as a number
///   options  a constructor with more than 20 options
///   unset    an option no app and no package passes
///
/// `kept` there names what is right as it is, with the reason.
///
/// It reads the syntax only, so it takes a few seconds. Without `--check` it
/// lists every place.
void main(List<String> args) {
  final root = Directory.current.path;
  final rules =
      (jsonDecode(File('$root/tool/design/kit_rules.json').readAsStringSync())
              as Map<String, Object?>)['rules']!
          as Map<String, Object?>;
  final found = findKitRuleBreaks(
    kit: readDart(
      Directory('$root/packages/catch_ui/lib'),
      root,
      generated: false,
    ),
    callers: [
      for (final group in ['apps', 'packages'])
        for (final entry in Directory(
          '$root/$group',
        ).listSync().whereType<Directory>())
          if (!entry.path.endsWith('/catch_test_support') &&
              !entry.path.endsWith('/catch_ui_lints'))
            readDart(Directory('${entry.path}/lib'), root),
    ].fold({}, (all, some) => all..addAll(some)),
  );
  for (final MapEntry(key: id, value: rule) in rules.entries) {
    final (most, instead) = switch (rule) {
      {'most': final int most, 'instead': final String instead} => (
        most,
        instead,
      ),
      _ => throw FormatException('kit_rules.json: $id needs most and instead'),
    };
    final kept = {...?(rule as Map<String, Object?>)['kept'] as Map?};
    final places = [
      for (final place in found[id]!)
        if (kept.remove(keptName(place)) == null) place,
    ];
    if (kept.isNotEmpty) {
      stdout.writeln(
        '$id: no longer there, take out of `kept`: ${kept.keys.join(", ")}',
      );
      if (args.contains('--check')) exitCode = 1;
    }
    final over = places.length > most;
    if (!args.contains('--check') || over) places.forEach(stdout.writeln);
    stdout.writeln(switch (places.length) {
      final n when n > most => '$id: $n, and the limit is $most. $instead\n',
      final n when n < most =>
        '$id: $n, and the limit is $most. '
            'Lower `most` in tool/design/kit_rules.json to $n.\n',
      final n => '$id: $n, as before.\n',
    });
    if (over && args.contains('--check')) exitCode = 1;
  }
}

/// What `kept` in `kit_rules.json` calls a [place]: its file and what is there,
/// without the folder and the line, which move.
String keptName(String place) =>
    place.split('/').last.replaceFirst(RegExp(r':\d+ '), ' ');

/// The Dart files under [folder] by their path from [root].
Map<String, String> readDart(
  Directory folder,
  String root, {
  bool generated = true,
}) => {
  if (folder.existsSync())
    for (final file in folder.listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart') &&
          (generated ||
              !file.path.endsWith('.g.dart') &&
                  !file.path.contains('/generated/')))
        file.path.substring(root.length + 1): file.readAsStringSync(),
};

/// The places in [kit] that break each rule, in order. [callers] is every
/// file that may set an option, the kit's own included.
Map<String, List<String>> findKitRuleBreaks({
  required Map<String, String> kit,
  required Map<String, String> callers,
}) {
  final passed = <String, Set<String>>{};
  for (final source in callers.values) {
    parseString(
      content: source,
      throwIfDiagnostics: false,
    ).unit.accept(_Calls(passed));
  }
  final found = {
    for (final id in ['color', 'size', 'options', 'unset']) id: <String>[],
  };
  for (final path in kit.keys.toList()..sort()) {
    final parsed = parseString(content: kit[path]!, throwIfDiagnostics: false);
    void add(String id, AstNode node, String what) => found[id]!.add(
      '$path:${parsed.lineInfo.getLocation(node.offset).lineNumber} $what',
    );
    // The logo is a drawing and a font has its own axes: no sizes of the kit.
    if (!path.contains('/brand/') &&
        !path.contains('wordmark') &&
        !path.endsWith('catch_fonts.dart')) {
      parsed.unit.accept(_Values(add));
    }
    for (final type in parsed.unit.declarations.whereType<ClassDeclaration>()) {
      final owner = type.namePart.typeName.lexeme;
      if (owner.startsWith('_')) continue;
      for (final member
          in type.body.members.whereType<ConstructorDeclaration>()) {
        final named = member.name?.lexeme;
        if (named?.startsWith('_') ?? false) continue;
        final name = named == null ? owner : '$owner.$named';
        final options = member.parameters.parameters;
        if (options.length > 20) {
          add('options', member, '$name has ${options.length}');
        }
        for (final option in options) {
          // `this._child` is passed as `child:`.
          final label = option.name?.lexeme.replaceFirst(RegExp('^_'), '');
          if (!option.isOptionalNamed || label == null || label == 'key') {
            continue;
          }
          if (passed[name]?.contains(label) ?? false) continue;
          // `.inline(…)` names no class, so it may be any of them.
          if (passed['.${named ?? 'new'}']?.contains(label) ?? false) continue;
          add('unset', option, '$name $label');
        }
      }
    }
  }
  return found;
}

/// Which options each constructor is called with, by its name.
final class _Calls extends RecursiveAstVisitor<void> {
  _Calls(this.passed);

  final Map<String, Set<String>> passed;
  String? _owner;
  String? _parent;

  void _add(String name, Iterable<String> options) =>
      passed.putIfAbsent(name, () => {}).addAll(options);

  void _call(String name, ArgumentList list) => _add(name, [
    for (final argument in list.arguments)
      if (argument is NamedArgument) argument.name.lexeme,
  ]);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _owner = node.namePart.typeName.lexeme;
    _parent = node.extendsClause?.superclass.name.lexeme;
    super.visitClassDeclaration(node);
    _owner = _parent = null;
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    // `super.gap` hands it to the parent's constructor.
    final above = node.initializers
        .whereType<SuperConstructorInvocation>()
        .firstOrNull;
    _add(_named(_parent ?? '', above?.constructorName?.name), [
      for (final option in node.parameters.parameters)
        if (option is SuperFormalParameter) option.name.lexeme,
    ]);
    if (node.redirectedConstructor case final to?) {
      _add(_named(to.type.name.lexeme, to.name?.name), [
        for (final option in node.parameters.parameters)
          if (option.isNamed) ?option.name?.lexeme,
      ]);
    }
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    _call(switch (target) {
      null => node.methodName.name,
      SimpleIdentifier() => '${target.name}.${node.methodName.name}',
      _ => '',
    }, node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    // Without types, `CatchChip.choice(…)` reads as a class with a prefix.
    final prefix = type.importPrefix?.name.lexeme;
    final name = type.name.lexeme;
    _call(
      _named(
        prefix == null ? name : '$prefix.$name',
        node.constructorName.name?.name,
      ),
      node.argumentList,
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitDotShorthandInvocation(DotShorthandInvocation node) {
    _call('.${node.memberName.name}', node.argumentList);
    super.visitDotShorthandInvocation(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _call('.${node.constructorName.name}', node.argumentList);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitRedirectingConstructorInvocation(
    RedirectingConstructorInvocation node,
  ) {
    _call(_named(_owner ?? '', node.constructorName?.name), node.argumentList);
    super.visitRedirectingConstructorInvocation(node);
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    _call(_named(_parent ?? '', node.constructorName?.name), node.argumentList);
    super.visitSuperConstructorInvocation(node);
  }

  static String _named(String owner, String? name) =>
      name == null || name == 'new' ? owner : '$owner.$name';
}

/// The colours and sizes written as numbers.
final class _Values extends RecursiveAstVisitor<void> {
  _Values(this.add);

  final void Function(String id, AstNode node, String what) add;

  /// What an option or a constant that holds a size is called.
  static final _isSize = RegExp(
    r'(?:^_?(?:width|height|size|dimension|radius|spacing|runSpacing|gap|indent|endIndent|dash|dot|ring|grid|glyph|stroke|edge|top|bottom|left|right|start|end|horizontal|vertical|all|elevation|extent|thickness)|Width|Height|Size|Radius|Spacing|Gap|Extent|Dot|Selected)$',
  );
  static const _sizes = {
    'BorderRadius',
    'EdgeInsets',
    'EdgeInsetsDirectional',
    'Radius',
    'Size',
    'SizedBox',
  };

  static const _shorthands = {
    'all',
    'circular',
    'fromLTRB',
    'only',
    'square',
    'symmetric',
  };

  /// A number above 1: 0 is nothing, 1 is a hairline or all of something.
  static bool _isRaw(Expression? value) => switch (value) {
    IntegerLiteral(:final value?) => value > 1,
    DoubleLiteral(:final value) => value > 1,
    PrefixExpression(:final operand) => _isRaw(operand),
    ConditionalExpression(:final thenExpression, :final elseExpression) =>
      _isRaw(thenExpression) || _isRaw(elseExpression),
    _ => false,
  };

  void _arguments(AstNode call, String owner, ArgumentList list) {
    if (owner == 'Color' &&
        _isRaw(list.arguments.firstOrNull?.argumentExpression)) {
      add('color', call, call.toSource());
    }
    final ofSize = _sizes.contains(owner);
    for (final argument in list.arguments) {
      final (label, value) = switch (argument) {
        NamedArgument(:final name, :final argumentExpression) => (
          name.lexeme,
          argumentExpression,
        ),
        _ => (null, argument as Expression),
      };
      // A text style's height is a share of its size.
      if (label == 'height' && value is DoubleLiteral && value.value < 3) {
        continue;
      }
      if (label == 'alpha' && value is DoubleLiteral) {
        add('color', argument, argument.toSource());
      } else if (_isRaw(value) &&
          (ofSize || label != null && _isSize.hasMatch(label))) {
        add('size', argument, argument.toSource());
      }
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    _arguments(
      node,
      target is SimpleIdentifier ? target.name : node.methodName.name,
      node.argumentList,
    );
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    _arguments(
      node,
      type.importPrefix?.name.lexeme ?? type.name.lexeme,
      node.argumentList,
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == 'Colors' && node.identifier.name != 'transparent') {
      add('color', node, node.toSource());
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitDotShorthandInvocation(DotShorthandInvocation node) {
    // `.all(12)` names no class: as a colour or a corner it is a size too.
    _arguments(
      node,
      _shorthands.contains(node.memberName.name) ? 'EdgeInsets' : '',
      node.argumentList,
    );
    super.visitDotShorthandInvocation(node);
  }

  @override
  void visitFormalParameterDefaultClause(FormalParameterDefaultClause node) {
    final option = node.parent;
    if (option is FormalParameter &&
        _isRaw(node.value) &&
        _isSize.hasMatch(option.name?.lexeme ?? '')) {
      add('size', node, '${option.name?.lexeme} = ${node.value.toSource()}');
    }
    super.visitFormalParameterDefaultClause(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.isConst &&
        _isRaw(node.initializer) &&
        _isSize.hasMatch(node.name.lexeme)) {
      add('size', node, node.toSource());
    }
    super.visitVariableDeclaration(node);
  }
}
