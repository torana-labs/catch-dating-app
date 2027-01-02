import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// An event's day and time are the ones on the clock where it takes place.
/// `startTime` and `endTime` are instants, which a formatter and `.hour` read
/// on the phone's own clock: abroad, that is another hour and often another
/// day. Comparing instants stays as it is.
class CatchEventClockRule extends AnalysisRule {
  CatchEventClockRule()
    : super(
        name: code.lowerCaseName,
        description: "Writes an event's time as the clock there shows it.",
      );

  static const code = LintCode(
    'catch_event_time_on_its_own_clock',
    "This reads the event's time on the phone's clock, which is wrong in "
        'another time zone. Use localStartTime or localEndTime.',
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
        path.contains('/widgetbook/lib/') ||
        path.contains('/catch_test_support/lib/') ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      return;
    }
    registry.addSimpleIdentifier(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final CatchEventClockRule rule;

  /// What has a `localStartTime` beside its `startTime`.
  static const _events = <String>{
    'Event', r'_$Event', 'ExternalEvent', r'_$ExternalEvent', //
    'GuestEventCard', 'PageEvent', 'EventPage',
  };

  static const _formatters = <String>{
    'AppTimeFormatters', 'EventFormatters', 'DateFormat', 'DateUtils', //
  };

  /// These measure how long ago an instant was.
  static const _instants = <String>{
    'chatTimestamp', 'compactRelativeTime', //
  };

  static const _clockParts = <String>{
    'year', 'month', 'day', 'weekday', 'hour', 'minute', 'toLocal', //
  };

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name != 'startTime' && node.name != 'endTime') return;
    if (node.element?.baseElement.enclosingElement
        case final InterfaceElement owner when _events.contains(owner.name)) {
      final read = switch (node.parent) {
        final PrefixedIdentifier parent when parent.identifier == node =>
          parent,
        final PropertyAccess parent when parent.propertyName == node => parent,
        _ => node,
      };
      if (_onPhoneClock(read)) {
        rule.reportAtNode(read);
      } else if (_kept(read) case final variable?) {
        final uses = _Uses(variable);
        read.thisOrAncestorOfType<FunctionBody>()?.accept(uses);
        uses.found.where(_onPhoneClock).forEach(rule.reportAtNode);
      }
    }
  }

  /// The local variable [read] is kept in, as it is.
  static Element? _kept(Expression read) => switch (_whole(read).parent) {
    final VariableDeclaration kept => kept.declaredFragment?.element,
    _ => null,
  };

  static bool _onPhoneClock(Expression read) {
    final value = _whole(read);
    final parent = value.parent;
    if (parent is PrefixedIdentifier && parent.prefix == value) {
      return _clockParts.contains(parent.identifier.name);
    }
    if (parent is PropertyAccess && parent.target == value) {
      return _clockParts.contains(parent.propertyName.name);
    }
    if (parent is MethodInvocation && parent.target == value) {
      return _clockParts.contains(parent.methodName.name);
    }
    final call = parent?.thisOrAncestorOfType<ArgumentList>()?.parent;
    if (parent is! ArgumentList && parent is! NamedArgument ||
        call is! MethodInvocation ||
        _instants.contains(call.methodName.name)) {
      return false;
    }
    final owner = call.methodName.element?.baseElement.enclosingElement;
    return owner != null && _formatters.contains(owner.name);
  }

  /// [read] with the parentheses, `!` and choices around it.
  static Expression _whole(Expression read) {
    var value = read;
    while (true) {
      final parent = value.parent;
      if (parent is ParenthesizedExpression ||
          parent is PostfixExpression ||
          parent is ConditionalExpression && parent.condition != value ||
          parent is BinaryExpression && parent.operator.lexeme == '??') {
        value = parent! as Expression;
      } else {
        return value;
      }
    }
  }
}

class _Uses extends RecursiveAstVisitor<void> {
  _Uses(this.variable);

  final Element variable;
  final found = <SimpleIdentifier>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element == variable) found.add(node);
  }
}
