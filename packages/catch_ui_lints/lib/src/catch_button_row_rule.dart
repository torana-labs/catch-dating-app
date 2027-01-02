import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'flutter_libraries.dart';

/// Buttons side by side are a `CatchActionRow`, which measures their labels and
/// stacks them when one would not fit on its line. So a `CatchButton` in a
/// `Row`, a `Wrap` or a `CatchStack` row beside another, or stretched by hand
/// with `Expanded`, is reported.
class CatchButtonRowRule extends AnalysisRule {
  CatchButtonRowRule()
    : super(
        name: code.lowerCaseName,
        description: 'Buttons side by side are a CatchActionRow.',
      );

  static const code = LintCode(
    'catch_button_row_measures_labels',
    'Put buttons that stand side by side in a CatchActionRow: a primary with a '
        'quiet secondary, or CatchActionRow.equal for two that weigh the same. '
        'It measures the labels and stacks them when one would not fit.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  bool get canUseParsedResult => false;

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final path = context.definingUnit.file.path.replaceAll(r'\', '/');
    // The gallery shows the button's kinds beside each other.
    if (!path.contains('/lib/') ||
        path.contains('/widgetbook/') ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      return;
    }
    registry.addInstanceCreationExpression(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final CatchButtonRowRule rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = _typeOf(node);
    if (_isFlutter(node) && const {'Expanded', 'Flexible'}.contains(type)) {
      _buttonIn(_argument(node, 'child')).forEach(rule.reportAtNode);
    }
    final isRow = switch (type) {
      'Row' || 'Wrap' => _isFlutter(node),
      'CatchStack' =>
        _isCatchUi(node) &&
            (const {
                  'rail',
                  'gridLine',
                }.contains(node.constructorName.name?.name) ||
                _argument(node, 'direction')?.toSource() ==
                    'CatchStackDirection.row'),
      _ => false,
    };
    final children = _argument(node, 'children');
    if (!isRow || children is! ListLiteral) return;
    final held = children.elements.expand(_childrenOf).toList();
    if (held.length < 2) return;
    held
        .expand((buttons) => buttons)
        .toSet()
        .where((button) => !_isStretched(button))
        .forEach(rule.reportAtNode);
  }

  /// The buttons of each child [element] puts in the row. Either branch of a
  /// condition is one child, and a loop makes at least two.
  Iterable<List<Expression>> _childrenOf(CollectionElement element) sync* {
    if (element case SpreadElement(:final ListLiteral expression)) {
      yield* expression.elements.expand(_childrenOf);
      return;
    }
    final buttons = [
      for (final child in _expressions(element)) ..._buttonIn(child),
    ];
    if (buttons.isEmpty) return;
    yield buttons;
    if (element is ForElement) yield buttons;
  }

  bool _isStretched(Expression button) {
    final holder = button.thisOrAncestorMatching(
      (node) =>
          node is InstanceCreationExpression &&
          const {
            'Expanded',
            'Flexible',
            'Row',
            'Wrap',
            'CatchStack',
          }.contains(_typeOf(node)),
    );
    return holder is InstanceCreationExpression &&
        const {'Expanded', 'Flexible'}.contains(_typeOf(holder));
  }

  Iterable<Expression> _expressions(CollectionElement? element) sync* {
    switch (element) {
      case final Expression expression:
        yield expression;
      case IfElement(:final thenElement, :final elseElement):
        yield* _expressions(thenElement);
        yield* _expressions(elseElement);
      case ForElement(:final body):
        yield* _expressions(body);
      case NullAwareElement(:final value):
        yield value;
      case _:
    }
  }

  /// The buttons [expression] shows: itself, either branch, or what a Flutter
  /// wrapper or builder holds.
  Iterable<Expression> _buttonIn(Expression? expression) sync* {
    switch (expression) {
      case ParenthesizedExpression(:final expression):
        yield* _buttonIn(expression);
      case ConditionalExpression(:final thenExpression, :final elseExpression):
        yield* _buttonIn(thenExpression);
        yield* _buttonIn(elseExpression);
      case final InstanceCreationExpression creation:
        if (_isCatchUi(creation) &&
            _typeOf(creation) == 'CatchButton' &&
            // Plain words, such as Undo beside Clear, have no box to share,
            // and the kit's own rows place their own kinds.
            creation.constructorName.name == null) {
          yield creation;
        } else if (_isFlutter(creation)) {
          yield* _buttonIn(_argument(creation, 'child'));
          final builder = _argument(creation, 'builder');
          if (builder is FunctionExpression) {
            final body = builder.body;
            if (body is ExpressionFunctionBody) {
              yield* _buttonIn(body.expression);
            }
          }
        }
      case _:
    }
  }

  Expression? _argument(InstanceCreationExpression node, String name) {
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == name) {
        return argument.argumentExpression;
      }
    }
    return null;
  }

  String? _typeOf(InstanceCreationExpression node) =>
      _constructor(node)?.enclosingElement.name;

  bool _isFlutter(InstanceCreationExpression node) =>
      isFlutterLibraryUri(_constructor(node)?.library.uri.toString());

  bool _isCatchUi(InstanceCreationExpression node) =>
      _constructor(
        node,
      )?.library.uri.toString().startsWith('package:catch_ui/') ==
      true;

  ConstructorElement? _constructor(InstanceCreationExpression node) {
    final element = node.constructorName.element?.baseElement;
    return element is ConstructorElement ? element : null;
  }
}
