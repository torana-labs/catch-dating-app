import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// A list row ends in exactly one thing, named by `CatchIndexRow.end`. Host
/// and the insights parts have moved to it, so there a row without `end`, or
/// one that passes a setting `end` replaced, is a step back.
class CatchRowEndRule extends AnalysisRule {
  CatchRowEndRule()
    : super(
        name: code.lowerCaseName,
        description: 'A Host list row names its one end.',
      );

  static const code = LintCode(
    'catch_index_row_uses_end',
    'Give CatchIndexRow one end: a CatchRowEnd (none, opens, value, action '
        'or control). trailing, status, statusTone, action, value and chevron '
        'are retiring.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// Where the rule holds. Other packages join as their rows move.
  static const _moved = <String>{
    '/apps/host/lib/',
    '/packages/catch_insights/lib/',
  };

  /// The create flow. Left out on 23 Dec 2026 because its own change is
  /// rewriting these screens; that change converts their rows and deletes this
  /// line.
  static const _createFlow = '/apps/host/lib/create/';

  /// Rows that end in something the closed list has no place for, and how many
  /// each file holds (23 Dec 2026). Each waits for a design answer: two buttons
  /// (a named invite's Copy and Turn off, a sweep's Back and Call) and a strip
  /// of faces (the event's door team). Nothing is added here.
  static const _undecided = <String, int>{
    '/apps/host/lib/events/access/event_share_body.dart': 1,
    '/apps/host/lib/events/event_workspace_body.dart': 1,
    '/apps/host/lib/live/formats/formats_sweep_body.dart': 1,
  };

  static const _retiring = <String>{
    'trailing',
    'status',
    'statusTone',
    'action',
    'value',
    'chevron',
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
    if (!_moved.any(path.contains) || path.contains(_createFlow)) return;
    final allowed = _undecided.entries
        .where((entry) => path.endsWith(entry.key))
        .fold(0, (total, entry) => total + entry.value);
    registry.addInstanceCreationExpression(this, _Visitor(this, allowed));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.allowed);

  final CatchRowEndRule rule;

  /// Rows this file may still leave on the retiring settings.
  int allowed;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement ||
        constructor.enclosingElement.name != 'CatchIndexRow' ||
        !constructor.library.uri.toString().startsWith('package:catch_ui/')) {
      return;
    }
    final names = {
      for (final argument in node.argumentList.arguments)
        if (argument is NamedArgument) argument.name.lexeme,
    };
    if (names.contains('end') &&
        names.intersection(CatchRowEndRule._retiring).isEmpty) {
      return;
    }
    if (allowed > 0) {
      allowed -= 1;
      return;
    }
    rule.reportAtNode(node.constructorName);
  }
}
