import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import 'catch_empty_state_pending.dart';

/// A place that can be empty says why, in a CatchEmptyReason.
///
/// Three ways round that are closed:
///  * `CatchEmptyState(...)`, where the screen may leave
///    out what to do next. `CatchEmptyState.because` takes a reason.
///  * `CatchSection(empty: '...')`, one line with nothing to do next.
///    `CatchSection.whenEmpty` takes a reason.
///  * A CatchSection whose rows all come from a list, with no reason: when the
///    list is empty the section is a bare title, or nothing at all. It needs
///    `whenEmpty`, or rows built from a CatchFilled list.
///
/// The rule reads the children written in the section itself. Rows built in a
/// variable first are left to review.
class CatchEmptyStateRule extends AnalysisRule {
  CatchEmptyStateRule()
    : super(
        name: code.lowerCaseName,
        description: 'A place that can be empty says why.',
      );

  static const code = LintCode(
    'catch_empty_state_says_why',
    '{0}',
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
        path.contains('/widgetbook/') ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      return;
    }
    // The design system draws the reasons.
    final library = context.libraryElement?.uri;
    if (library?.scheme == 'package' &&
        library?.path.startsWith('catch_ui/') == true) {
      return;
    }
    registry.addInstanceCreationExpression(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final CatchEmptyStateRule rule;
  final RuleContext context;

  /// The list names files, and a `part` is a file of its own. The context's
  /// path is the library's, so a part has to be looked up by the unit in hand.
  bool get _isPending => catchEmptyStatePending.any(
    (context.currentUnit ?? context.definingUnit).file.path
        .replaceAll(r'\', '/')
        .endsWith,
  );

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement ||
        !constructor.library.uri.toString().startsWith('package:catch_ui/') ||
        _isPending) {
      return;
    }
    switch (constructor.enclosingElement.name) {
      case 'CatchEmptyState' when constructor.name != 'because':
        rule.reportAtNode(
          node.constructorName,
          arguments: const [
            'Say why this is empty with CatchEmptyState.because(reason), which '
                'carries the next step as well as the words.',
          ],
        );
      case 'CatchSection':
        _checkSection(node);
    }
  }

  void _checkSection(InstanceCreationExpression node) {
    final arguments = {
      for (final argument
          in node.argumentList.arguments.whereType<NamedArgument>())
        argument.name.lexeme: argument.argumentExpression,
    };
    if (arguments['empty'] case final empty?) {
      rule.reportAtNode(
        empty,
        arguments: const [
          'Say why this section is empty with whenEmpty, which carries the '
              'next step as well as the words.',
        ],
      );
      return;
    }
    if (arguments.containsKey('whenEmpty')) return;
    final children = arguments['children']?.unParenthesized;
    if (children is ListLiteral &&
        children.elements.isNotEmpty &&
        children.elements.every(_mayBeNothing) &&
        children.elements.any(_drawsData)) {
      rule.reportAtNode(
        children,
        arguments: const [
          'These rows all come from a list that may be empty. Add whenEmpty, '
              'or build them from CatchFilled.of(list).',
        ],
      );
    }
  }

  /// Whether [element] can leave the section without a row.
  bool _mayBeNothing(CollectionElement element) => switch (element) {
    ForElement(:final forLoopParts) => switch (forLoopParts) {
      ForEachParts(:final iterable) => !_isFilled(iterable),
      // A counted loop to a number written in place: a loading skeleton.
      ForParts(
        condition: BinaryExpression(rightOperand: IntegerLiteral(:final value)),
      ) =>
        value == 0,
      _ => true,
    },
    SpreadElement(:final expression) => !_isFilled(expression),
    IfElement(:final thenElement, :final elseElement) =>
      elseElement == null ||
          _mayBeNothing(thenElement) ||
          _mayBeNothing(elseElement),
    _ => false,
  };

  bool _drawsData(CollectionElement element) => switch (element) {
    ForElement() || SpreadElement() => true,
    IfElement(:final thenElement, :final elseElement) =>
      _drawsData(thenElement) ||
          (elseElement != null && _drawsData(elseElement)),
    _ => false,
  };

  /// A CatchFilled list, a mapping of one, a list written out in place, or
  /// every value of an enum.
  bool _isFilled(Expression expression) {
    final value = expression.unParenthesized;
    if (value.staticType case InterfaceType(
      :final element,
    ) when element.name == 'CatchFilled') {
      return true;
    }
    return switch (value) {
      ListLiteral(:final elements) => !elements.every(_mayBeNothing),
      PropertyAccess(:final realTarget, :final propertyName) =>
        propertyName.name == 'indexed' && _isFilled(realTarget),
      PrefixedIdentifier(:final prefix, :final identifier) =>
        identifier.name == 'indexed' && _isFilled(prefix) ||
            identifier.name == 'values' && prefix.element is EnumElement,
      MethodInvocation(:final realTarget, :final methodName) =>
        realTarget != null &&
            const {'map', 'toList'}.contains(methodName.name) &&
            _isFilled(realTarget),
      _ => false,
    };
  }
}
