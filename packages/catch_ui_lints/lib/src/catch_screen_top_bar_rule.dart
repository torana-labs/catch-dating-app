import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// A screen has a top bar unless it is on the approved list, and the frame
/// draws it.
///
/// `CatchScreen` and `CatchScreen.fixed` take a null top bar, so one that was
/// forgotten looks the same as one left out on purpose: [withoutTopBar] names
/// the screens that mean it. `CatchScreen.fullBleed` has no top bar and no
/// status banner, so one built by hand in its body loses the banner and the
/// scroll hairline: a screen with a top bar uses the slot.
class CatchScreenTopBarRule extends AnalysisRule {
  CatchScreenTopBarRule()
    : super(
        name: code.lowerCaseName,
        description: 'A screen has a top bar, and the frame draws it.',
      );

  static const code = LintCode(
    'catch_screen_has_top_bar',
    '{0}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The screens drawn with no top bar, and why. The gate that runs this rule
  /// fails when one of these files no longer exists.
  static const withoutTopBar = <String, String>{
    '/packages/catch_pages/lib/startup/splash_screen.dart':
        'The brand mark is all there is while the app starts.',
    '/packages/catch_pages/lib/frame/routing/route_loading_screen.dart':
        'It holds the startup frame until the route is known.',
    '/packages/catch_pages/lib/frame/force_update/update_required_screen.dart':
        'Updating is the only way on.',
    '/packages/catch_pages/lib/sign_in/sign_in_screen.dart':
        'The brand header carries its one action.',
    '/apps/consumer/lib/payments/payment_confirmation_loading_screen.dart':
        'The booked event, which names the bar, is still loading.',
    '/apps/host/lib/create/create_screen.dart':
        'A spinner while the saved draft is read.',
    '/packages/catch_pages/lib/chat/chat_screen.dart':
        'Beside the inbox the pane header stands in for the bar.',
    '/packages/catch_pages/lib/chat/event_chat_screen.dart':
        'Beside the inbox the pane header stands in for the bar.',
    '/apps/host/lib/people/messages_screen.dart':
        'The conversation pane header carries the person and back.',
    '/apps/host/lib/programs/planner/program_id_tracker_screen.dart':
        'The pane header carries the title and back.',
    '/apps/host/lib/programs/planner/program_rooms_screen.dart':
        'The pane header carries the title and back.',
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
    // The design system composes its own frames, and Widgetbook shows a body
    // in a bare one.
    final library = context.libraryElement?.uri;
    if (library?.scheme == 'package' &&
        (library!.path.startsWith('catch_ui/') ||
            library.path.startsWith('widgetbook_workspace/'))) {
      return;
    }
    registry.addInstanceCreationExpression(
      this,
      _Visitor(this, mayOmit: withoutTopBar.keys.any('/$path'.endsWith)),
    );
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, {required this.mayOmit});

  final CatchScreenTopBarRule rule;
  final bool mayOmit;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    switch (_catchUiConstructor(node)) {
      case ('CatchScreen', 'new' || '' || 'fixed'):
        final passed = node.argumentList.arguments
            .whereType<NamedArgument>()
            .any(
              (argument) =>
                  argument.name.lexeme == 'topBar' &&
                  argument.argumentExpression.unParenthesized is! NullLiteral,
            );
        if (passed || mayOmit) return;
        rule.reportAtNode(
          node.constructorName,
          arguments: [
            'This screen has no top bar. Pass one, or add the screen and the '
                'reason to CatchScreenTopBarRule.withoutTopBar.',
          ],
        );
      case ('CatchTopBar', _):
        final inFullBleed = node.thisOrAncestorMatching(
          (ancestor) =>
              ancestor is InstanceCreationExpression &&
              _catchUiConstructor(ancestor) == ('CatchScreen', 'fullBleed'),
        );
        if (inFullBleed == null) return;
        rule.reportAtNode(
          node.constructorName,
          arguments: [
            'A full-bleed screen has no top bar. Use CatchScreen or '
                'CatchScreen.fixed and pass this one as topBar.',
          ],
        );
    }
  }

  /// The class and constructor name, or null outside the design system.
  (String?, String?)? _catchUiConstructor(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement ||
        !constructor.library.uri.toString().startsWith('package:catch_ui/')) {
      return null;
    }
    return (constructor.enclosingElement.name, constructor.name);
  }
}
