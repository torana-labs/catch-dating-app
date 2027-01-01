import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'flutter_libraries.dart';

/// Buttons share a row in a `CatchStack`, which stacks them when a label would
/// not fit on one line. It asks its own children, so a `CatchButton` stretched
/// by hand with `Expanded`, or wrapped in another widget inside an equal row,
/// is one it cannot see.
class CatchButtonRowRule extends AnalysisRule {
  CatchButtonRowRule()
    : super(
        name: code.lowerCaseName,
        description: 'Buttons side by side are measured by their CatchStack.',
      );

  static const code = LintCode(
    'catch_button_row_measures_labels',
    'Make this CatchButton a direct child of a CatchStack row with equal: true, '
        'or beside a railWidth: CatchStackSize.fit rail. The stack measures the '
        'label and stacks the buttons when it would not fit on one line. For '
        'an anchor, give the button a GlobalKey instead of a Builder.',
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
    if (!path.contains('/lib/') ||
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
    if (type != 'CatchStack' || !_isCatchUi(node)) return;
    final equal = _argument(node, 'equal');
    if (equal is! BooleanLiteral || !equal.value) return;
    final children = _argument(node, 'children');
    if (children is! ListLiteral) return;
    for (final child in children.elements.expand(_expressions)) {
      if (child is InstanceCreationExpression && _isFlutter(child)) {
        _buttonIn(child).forEach(rule.reportAtNode);
      }
    }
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
        if (_isCatchUi(creation) && _typeOf(creation) == 'CatchButton') {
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
