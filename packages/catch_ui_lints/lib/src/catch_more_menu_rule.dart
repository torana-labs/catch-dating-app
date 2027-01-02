import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// "…" means one thing: `CatchActionMenu`, which draws it. The menu opens
/// inside the page, parts its commands into sections and is the only one on
/// its header. The icon on anything else is a menu built by hand, or a control
/// that opens something other than a menu.
class CatchMoreMenuRule extends AnalysisRule {
  CatchMoreMenuRule()
    : super(
        name: code.lowerCaseName,
        description: 'The "…" icon belongs to CatchActionMenu.',
      );

  static const code = LintCode(
    'catch_more_icon_uses_action_menu',
    'Use CatchActionMenu, which draws the "…" itself, keeps the menu inside '
        'the page and is the one on its header. A control that opens '
        'something else takes the icon of what it opens.',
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
        path.contains('/packages/catch_ui/lib/') ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      return;
    }
    registry.addSimpleIdentifier(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final CatchMoreMenuRule rule;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name != 'more') return;
    final element = node.element?.baseElement;
    if (element?.enclosingElement case final InterfaceElement owner
        when owner.name == 'CatchIcons' &&
            owner.library.uri.toString().startsWith('package:catch_ui/')) {
      rule.reportAtNode(node);
    }
  }
}
