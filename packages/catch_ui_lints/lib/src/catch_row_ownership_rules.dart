import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'flutter_libraries.dart';

/// Resolved ownership checks: aliases, prefixed imports and constructor tear-offs
/// obey the same boundaries as direct calls. This ships with the UI package.
class CatchRowOwnershipRules extends MultiAnalysisRule {
  CatchRowOwnershipRules()
    : super(
        name: 'catch_row_ownership_rules',
        description:
            'Keeps row content, Field interaction and Section geometry separate.',
      );

  static const internalGeometry = LintCode(
    'catch_row_geometry_is_internal',
    'Row paint, viewport and form-adapter internals may only be used by their exact Catch UI owners.',
    severity: DiagnosticSeverity.WARNING,
  );
  static const sectionMargin = LintCode(
    'catch_section_adds_no_side_margin',
    'Remove the side padding around this section. The page body or the sheet sets the margin, so every section starts on the same edge.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const interactionOwner = LintCode(
    'catch_field_owns_row_interaction',
    'Field owns row input and state paint. Remove the external row recognizer or background.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const dateTile = LintCode(
    'catch_index_row_keeps_its_date_tile',
    'Without a date this row loses its tile, and its title no longer lines up with the others. Pass CatchIndexRowDate.none with an icon instead of null.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  bool get canUseParsedResult => false;
  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    internalGeometry,
    sectionMargin,
    interactionOwner,
    dateTile,
  ];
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
    final visitor = _RowVisitor(this, path, context.libraryElement?.uri);
    registry.addInstanceCreationExpression(this, visitor);
    registry.addConstructorReference(this, visitor);
  }
}

class _RowVisitor extends SimpleAstVisitor<void> {
  _RowVisitor(this.rule, this.path, this.library);
  final CatchRowOwnershipRules rule;
  final String path;
  final Uri? library;
  bool owns(Set<String> owners) =>
      library?.scheme == 'package' &&
      library?.path.startsWith('catch_ui/') == true &&
      owners.any(path.endsWith);
  bool isUi(ConstructorElement? element, String type) =>
      element?.enclosingElement.name == type &&
      element?.library.uri.toString().startsWith('package:catch_ui/') == true;

  void checkInternal(AstNode node, ConstructorElement? element) {
    final allowed = switch (element?.enclosingElement.name) {
      'CatchRowPressSurface' => const {
        '/lib/src/components/catch_button.dart',
        '/lib/src/components/catch_calendar.dart',
        '/lib/src/components/catch_choice_button.dart',
        '/lib/src/components/catch_choice_tile.dart',
        '/lib/src/components/catch_field_row.dart',
        '/lib/src/components/catch_index_row.dart',
        '/lib/src/components/catch_map.dart',
        '/lib/src/components/catch_menu_row.dart',
        '/lib/src/components/catch_section_more_row.dart',
        '/lib/src/components/catch_table.dart',
        '/lib/src/primitives/catch_surface.dart',
      },
      'CatchRowViewport' => const {
        '/lib/src/patterns/catch_navigation_viewport.dart',
        '/lib/src/patterns/catch_screen.dart',
      },
      'CatchRowViewportScope' => const {
        '/lib/src/patterns/catch_row_viewport.dart',
      },
      _ => null,
    };
    if (allowed != null &&
        element?.library.uri.toString().startsWith('package:catch_ui/') ==
            true &&
        !owns(allowed)) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchRowOwnershipRules.internalGeometry,
      );
    }
  }

  @override
  void visitConstructorReference(ConstructorReference node) =>
      checkInternal(node, node.constructorName.element);
  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final element = node.constructorName.element;
    checkInternal(node, element);
    if (isUi(element, 'CatchField')) _checkRowInteraction(node);
    if (isUi(element, 'CatchSection')) _checkSectionMargin(node);
    if (isUi(element, 'CatchIndexRow')) _checkDateTile(node);
  }

  /// A row whose tile comes and goes with its date moves its title.
  void _checkDateTile(InstanceCreationExpression node) {
    for (final argument in node.argumentList.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'date') {
        continue;
      }
      final date = argument.argumentExpression;
      final branches = switch (date) {
        ConditionalExpression(:final thenExpression, :final elseExpression) => [
          thenExpression,
          elseExpression,
        ],
        SwitchExpression(:final cases) => [
          for (final branch in cases) branch.expression,
        ],
        _ => const <Expression>[],
      };
      if (branches.any((branch) => branch is NullLiteral)) {
        rule.reportAtNode(
          date,
          diagnosticCode: CatchRowOwnershipRules.dateTile,
        );
      }
    }
  }

  /// A feature may not wrap a Field in its own recognizer or fill.
  void _checkRowInteraction(InstanceCreationExpression node) {
    if (library?.path.startsWith('catch_ui/') == true) return;
    for (
      var ancestor = node.parent;
      ancestor != null &&
          ancestor is! FunctionDeclaration &&
          ancestor is! MethodDeclaration;
      ancestor = ancestor.parent
    ) {
      if (ancestor is! InstanceCreationExpression) continue;
      final parent = ancestor.constructorName.element;
      if (isUi(parent, 'CatchSection')) return;
      if (!isFlutterLibraryUri(parent?.library.uri.toString())) continue;
      final type = parent?.enclosingElement.name;
      final statePaint =
          const {'ColoredBox', 'DecoratedBox'}.contains(type) ||
          type == 'Container' &&
              ancestor.argumentList.arguments.whereType<NamedArgument>().any(
                (a) => const {
                  'color',
                  'decoration',
                  'foregroundDecoration',
                }.contains(a.name.lexeme),
              );
      if (statePaint ||
          const {
            'GestureDetector',
            'InkWell',
            'InkResponse',
            'MouseRegion',
            'Listener',
            'Focus',
          }.contains(type)) {
        rule.reportAtNode(
          node,
          diagnosticCode: CatchRowOwnershipRules.interactionOwner,
        );
        return;
      }
    }
  }

  /// A section starts on the edge its page body, sheet or tile set. Side
  /// padding between the two pushes it in from its neighbours.
  void _checkSectionMargin(InstanceCreationExpression node) {
    for (
      var ancestor = node.parent;
      ancestor != null &&
          ancestor is! FunctionDeclaration &&
          ancestor is! MethodDeclaration;
      ancestor = ancestor.parent
    ) {
      if (ancestor is! InstanceCreationExpression) continue;
      final parent = ancestor.constructorName.element;
      if (const {
        'CatchPageBody',
        'CatchSection',
        'CatchSheet',
        'CatchSurface',
      }.any((owner) => isUi(parent, owner))) {
        return;
      }
      if (!const {
            'Padding',
            'SliverPadding',
            'Container',
          }.contains(parent?.enclosingElement.name) ||
          !isFlutterLibraryUri(parent?.library.uri.toString())) {
        continue;
      }
      final padding = ancestor.argumentList.arguments
          .whereType<NamedArgument>()
          .where((argument) => argument.name.lexeme == 'padding')
          .firstOrNull
          ?.argumentExpression;
      if (padding != null && !_verticalOnly(padding)) {
        rule.reportAtNode(
          node,
          diagnosticCode: CatchRowOwnershipRules.sectionMargin,
        );
        return;
      }
    }
  }

  bool _verticalOnly(Expression padding) {
    if (padding.toSource().endsWith('EdgeInsets.zero')) return true;
    // A named inset, such as CatchInsets.fieldSectionChildTop, by its value.
    final named = switch (padding) {
      PrefixedIdentifier(:final element) => element,
      PropertyAccess(:final propertyName) => propertyName.element,
      SimpleIdentifier(:final element) => element,
      _ => null,
    };
    final variable = named is PropertyAccessorElement ? named.variable : named;
    if (variable is VariableElement) {
      final value = variable.computeConstantValue();
      if (value == null) return true;
      return const [
        'left',
        'right',
        'start',
        'end',
      ].every((side) => _side(value, side) == 0);
    }
    if (padding is! InstanceCreationExpression) return true;
    final element = padding.constructorName.element;
    if (!const {
      'EdgeInsets',
      'EdgeInsetsDirectional',
    }.contains(element?.enclosingElement.name)) {
      return false;
    }
    if (!const {'only', 'symmetric'}.contains(element?.name)) return false;
    return padding.argumentList.arguments.whereType<NamedArgument>().every(
      (a) => const {'top', 'bottom', 'vertical'}.contains(a.name.lexeme),
    );
  }

  double _side(DartObject inset, String side) =>
      (inset.getField(side) ?? inset.getField('(super)')?.getField(side))
          ?.toDoubleValue() ??
      0;
}
