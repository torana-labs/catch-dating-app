import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// A top bar's labelled button goes in its `button` slot, where the bar sizes
/// it for the window and keeps it to one; a quiet text button is its `action`.
/// `actions` holds icon actions and menus only, so a `CatchButton` built
/// anywhere inside it, in any branch, is a hand-sized second button. A view of
/// a `CatchViewScreen` adds to the same bar, so its `actions` follow the same
/// rule and its button goes in `CatchScreenView.button`.
class CatchTopBarButtonRule extends AnalysisRule {
  CatchTopBarButtonRule()
    : super(
        name: code.lowerCaseName,
        description: "A top bar's button goes in its button slot.",
      );

  static const code = LintCode(
    'catch_top_bar_button_uses_slot',
    "Put a top bar's labelled button in CatchTopBar.button or "
        'CatchScreenView.button (CatchTopBarButton), which the bar sizes for '
        'the window and allows one, or a quiet text button in '
        'CatchTopBar.action. actions holds icon actions and menus only.',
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

bool _isCatchUi(ConstructorElement constructor, String owner) =>
    constructor.enclosingElement.name == owner &&
    constructor.library.uri.toString().startsWith('package:catch_ui/');

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final CatchTopBarButtonRule rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement ||
        !(_isCatchUi(constructor, 'CatchTopBar') ||
            _isCatchUi(constructor, 'CatchScreenView'))) {
      return;
    }
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'actions') {
        argument.argumentExpression.accept(_ButtonFinder(rule));
      }
    }
  }
}

class _ButtonFinder extends RecursiveAstVisitor<void> {
  _ButtonFinder(this.rule);

  final CatchTopBarButtonRule rule;

  // A callback may build anything; only the actions themselves count.
  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is ConstructorElement &&
        _isCatchUi(constructor, 'CatchButton')) {
      rule.reportAtNode(node);
      return;
    }
    super.visitInstanceCreationExpression(node);
  }
}
