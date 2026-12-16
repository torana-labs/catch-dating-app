import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

/// Switching between whole views of a screen goes through CatchViewScreen
/// only: the view lives in the link, one header owns the switcher, and a
/// switch never pushes a page. A segmented control over an enum named for
/// views (`...View`, `...Tab`) anywhere else, in any of its shapes, is a
/// hand-built view switch.
/// An enum that narrows a list is named for the filter instead (`...Filter`,
/// `...Range`, `...Segment`) and stays in the body.
class CatchViewSwitchRule extends AnalysisRule {
  CatchViewSwitchRule()
    : super(
        name: code.lowerCaseName,
        description: 'Views switch through CatchViewScreen only.',
      );

  static const code = LintCode(
    'catch_view_switch_requires_view_screen',
    'Switch between whole views of a screen with CatchViewScreen, the view '
        'named in the link. A segmented control over a View or Tab enum '
        'elsewhere is a hand-built view switch; an enum that narrows a list '
        'is named for the filter instead.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// Screens still to move onto CatchViewScreen, each removed by the change
  /// that moves it. Nothing is added here: a new view switch uses the frame.
  static const pending = <String>{
    // The event workspace: overview, guests, live and report.
    '/apps/host/lib/events/widgets/host_event_tab_bar.dart',
    // Live: now, guests, scores, format and room.
    '/apps/host/lib/live/live_body.dart',
    // The programme planner's views.
    '/apps/host/lib/programmes/planner/widgets/programme_tab_bar.dart',
    // A form's responses, questions and results.
    '/apps/host/lib/forms/responses_body.dart',
  };

  /// The controls that can switch views.
  static const _switchers = <String>{'CatchPageTabBar', 'CatchChoiceInput'};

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
        path.endsWith('.freezed.dart') ||
        pending.any(path.endsWith)) {
      return;
    }
    // The design system builds the switcher for the frame.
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

  final CatchViewSwitchRule rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement) return;
    final owner = constructor.enclosingElement;
    if (!CatchViewSwitchRule._switchers.contains(owner.name) ||
        !constructor.library.uri.toString().startsWith('package:catch_ui/')) {
      return;
    }
    final type = node.staticType;
    if (type is! InterfaceType || type.typeArguments.isEmpty) return;
    final value = type.typeArguments.first;
    if (value is! InterfaceType || value.element is! EnumElement) return;
    final name = value.element.name ?? '';
    if (name.endsWith('View') || name.endsWith('Tab')) {
      rule.reportAtNode(node);
    }
  }
}
