import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'catch_empty_state_pending.dart';

/// Where a spinner is right: the app is doing something the person started,
/// so there is no page or section on its way to draw in outline.
const catchSpinnerOwners = <String>{
  // Sending a message.
  '/packages/catch_pages/lib/chat/widgets/chat_input.dart',
  '/apps/host/lib/people/conversation/conversation_body.dart',
  // Opening the app.
  '/packages/catch_pages/lib/startup/splash_screen.dart',
  // Finding a place on the map.
  '/apps/host/lib/events/location_picker_screen.dart',
};

/// A page or section on its way is drawn in outline, not as a spinner, so
/// nothing jumps when it arrives.
///
/// The small dots and inline marks inside buttons and fields are other
/// constructors of CatchLoadingIndicator and stay free to use.
class CatchLoadingOutlineRule extends AnalysisRule {
  CatchLoadingOutlineRule()
    : super(
        name: code.lowerCaseName,
        description: 'A page or section loads as an outline.',
      );

  static const code = LintCode(
    'catch_loading_is_an_outline',
    'Draw what is on its way: CatchSkeleton.content around the layout, '
        'CatchSkeleton.page, or CatchSection.loading. A spinner is for work '
        'the person started, and its file is listed in catchSpinnerOwners.',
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
        path.contains('/catch_test_support/')) {
      return;
    }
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

  final CatchLoadingOutlineRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement) return;
    final name = constructor.enclosingElement.name;
    final own =
        name == 'CatchLoadingIndicator' &&
        (constructor.name == null || constructor.name == 'new') &&
        constructor.library.uri.toString().startsWith('package:catch_ui/');
    final raw = const {
      'CircularProgressIndicator',
      'CupertinoActivityIndicator',
    }.contains(name);
    if (!own && !raw) return;
    final file = (context.currentUnit ?? context.definingUnit).file.path
        .replaceAll(r'\', '/');
    if (catchSpinnerOwners.any(file.endsWith) ||
        catchEmptyStatePending.any(file.endsWith)) {
      return;
    }
    rule.reportAtNode(node.constructorName);
  }
}
