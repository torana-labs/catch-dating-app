import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// A page has one vertical scroll, and the screen frame owns it.
///
/// `CatchScreen` and `CatchScreenView` scroll their body, so a body that
/// scrolls itself under them is a second page scroll: two primary scrolls,
/// the clearance above the floating bar twice, and a page that stops where
/// the inner scroll ends. Such a body goes in `CatchScreen.fixed` or
/// `CatchScreenView.fixed`.
///
/// The rule reads the body argument itself, through parentheses and both
/// branches of a conditional. A body built in a widget of its own, and a
/// fixed body that does not scroll at all, are left to the tab-root scroll
/// tests: a fixed body may scroll anywhere inside it (an Expanded grid in a
/// column), which a reading of the expression cannot settle.
class CatchPageScrollOwnerRule extends AnalysisRule {
  CatchPageScrollOwnerRule()
    : super(
        name: code.lowerCaseName,
        description: 'The screen frame is the one owner of a page scroll.',
      );

  static const code = LintCode(
    'catch_one_page_scroll_owner',
    '{0}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The frames whose unnamed constructor scrolls the body.
  static const _frames = <String>{'CatchScreen', 'CatchScreenView'};

  /// Design-system widgets that always scroll themselves. CatchPaneLayout is
  /// not one: a feed scrolls with the page, and an unsplit editor is the form.
  static const _catchScrollOwners = <String>{
    'CatchPane',
    'CatchMessageList',
    'CatchNavigationViewport',
    'CatchWorkspacePaneScaffold',
  };

  /// Flutter scroll views; a horizontal one is not a page scroll.
  static const _flutterScrollViews = <String>{
    'ListView',
    'GridView',
    'CustomScrollView',
    'SingleChildScrollView',
    'NestedScrollView',
    'ReorderableListView',
  };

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
    // The design system composes its own frames.
    final library = context.libraryElement?.uri;
    if (library?.scheme == 'package' &&
        library?.path.startsWith('catch_ui/') == true) {
      return;
    }
    registry.addInstanceCreationExpression(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final CatchPageScrollOwnerRule rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement) return;
    if (!_isCatchUi(constructor)) return;
    if (!CatchPageScrollOwnerRule._frames.contains(
          constructor.enclosingElement.name,
        ) ||
        (constructor.name != 'new' && constructor.name != '')) {
      return;
    }
    for (final argument
        in node.argumentList.arguments.whereType<NamedArgument>()) {
      if (argument.name.lexeme == 'body') {
        _checkBody(argument.argumentExpression);
      }
    }
  }

  void _checkBody(Expression expression) {
    final body = expression.unParenthesized;
    if (body is ConditionalExpression) {
      _checkBody(body.thenExpression);
      _checkBody(body.elseExpression);
      return;
    }
    if (body is! InstanceCreationExpression) return;
    final constructor = body.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement) return;
    final name = constructor.enclosingElement.name ?? '';
    if (_scrollsItself(body, constructor, name)) {
      rule.reportAtNode(
        body,
        arguments: [
          'The screen scrolls its body, so $name here is a second page '
              'scroll. Pass a body that scrolls itself to CatchScreen.fixed '
              'or CatchScreenView.fixed.',
        ],
      );
    }
  }

  bool _scrollsItself(
    InstanceCreationExpression body,
    ConstructorElement constructor,
    String name,
  ) {
    if (_isCatchUi(constructor)) {
      return CatchPageScrollOwnerRule._catchScrollOwners.contains(name);
    }
    if (!constructor.library.uri.toString().startsWith('package:flutter/')) {
      return false;
    }
    if (!CatchPageScrollOwnerRule._flutterScrollViews.contains(name)) {
      return false;
    }
    for (final argument
        in body.argumentList.arguments.whereType<NamedArgument>()) {
      if (argument.name.lexeme == 'scrollDirection') {
        return !argument.argumentExpression.toSource().endsWith('horizontal');
      }
    }
    return true;
  }

  bool _isCatchUi(ConstructorElement constructor) =>
      constructor.library.uri.toString().startsWith('package:catch_ui/');
}
