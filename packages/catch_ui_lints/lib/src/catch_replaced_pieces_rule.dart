import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// Ways of building a page that every page has left, so that none comes back:
/// a date in an order of its own, a label drawn over a control, a control that
/// goes off while something saves, and a picture of a copied page.
/// `tool/ui_capture/audit/old_ways.json` counts the ways some pages still use;
/// one that reaches zero moves here.
class CatchReplacedPiecesRule extends MultiAnalysisRule {
  CatchReplacedPiecesRule()
    : super(
        name: 'catch_replaced_pieces_rule',
        description: 'Keeps pages off the ways they have all left.',
      );

  static const ownDate = LintCode(
    'catch_dates_are_day_first',
    'Write the date with AppTimeFormatters: every date in the apps is day first, such as Sat 12 Dec or 12 Dec 2026.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const ownLabel = LintCode(
    'catch_label_belongs_to_its_field',
    'This draws a label over a control by hand. Put the control in a CatchControlField: it draws the label, the help and the error where every field has them.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const offWhileSaving = LintCode(
    'catch_only_the_saving_button_waits',
    'This switches a control off while something saves. Only the button that saves changes while it saves: give it `loading:` or `status:`, a row `busy:`, and leave the other controls alone.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const drawnPage = LintCode(
    'catch_capture_opens_the_page',
    'This draws a copy of the page, which can differ from it without anyone seeing it. Open the page itself with its reads overridden, and press what the picture needs in `drive`.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  bool get canUseParsedResult => false;

  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    ownDate,
    ownLabel,
    offWhileSaving,
    drawnPage,
  ];

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final path = context.definingUnit.file.path.replaceAll(r'\', '/');
    if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) return;
    final capture = path.contains('/ui_captures/');
    final page = !capture && path.contains('/lib/') && !_drawsItsOwn(path);
    if (!capture && !page) return;
    registry.addInstanceCreationExpression(
      this,
      _Visitor(
        this,
        capture: capture,
        page: page,
        waits: page && !_waitsItself.any(path.endsWith),
        // The one place that says how the apps write a date.
        dates:
            page &&
            !path.endsWith('/packages/platform/lib/time/time_formatters.dart'),
      ),
    );
  }

  /// Where a control other than the button has to wait too.
  static const _waitsItself = <String>{
    // Leaving mid-save would skip the list's refresh, and the system's back waits too.
    'apps/host/lib/forms/form_automation_editor.dart',
    // The row's own button shows the work, and a person on the way to the list can't be changed.
    'apps/host/lib/programs/phone_import/widgets/phone_import_person_row.dart',
    // An open field takes words while the page waits, and these would be gone once the list is saved.
    'apps/host/lib/programs/planner/program_import_screen.dart',
    // The code goes to the number that stood there when it was asked for.
    'packages/catch_pages/lib/sign_in/sign_in_body.dart',
    // The answer being saved belongs to the person shown, so the arrows to the
    // next one wait for it.
    'apps/host/lib/forms/response_screen.dart',
    // What can be done with a membership next depends on the change that runs.
    'apps/consumer/lib/memberships/host_membership_section.dart',
    // The bookmark is what saves, and an icon in a top bar can't show it.
    'packages/catch_pages/lib/event/event_detail_screen.dart',
  };

  /// The kit draws its own parts, and its gallery shows each of them.
  static bool _drawsItsOwn(String path) =>
      path.contains('/packages/catch_ui/lib/') ||
      path.contains('/widgetbook/lib/');
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule, {
    required this.capture,
    required this.page,
    required this.waits,
    required this.dates,
  });

  final CatchReplacedPiecesRule rule;
  final bool capture;
  final bool page;
  final bool waits;
  final bool dates;

  /// A month before its day: `MMMd`, `yMMMd`, `MMMEd`, `yMd`.
  static final _monthFirst = RegExp(r'^y?M{1,4}(?:E{1,4})?d$');

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor is! ConstructorElement) return;
    final owner = constructor.enclosingElement.name;
    final name = constructor.name ?? 'new';
    final library = constructor.library.uri.toString();
    final kit = library.startsWith('package:catch_ui/');
    final code = switch (owner) {
      'CatchTopBar' when kit && capture => CatchReplacedPiecesRule.drawnPage,
      'DateFormat'
          when dates &&
              library.startsWith('package:intl/') &&
              (name == 'new' || _monthFirst.hasMatch(name)) =>
        CatchReplacedPiecesRule.ownDate,
      'CatchText' when kit && page && _isLabel(node) =>
        CatchReplacedPiecesRule.ownLabel,
      _ => null,
    };
    if (code != null) rule.reportAtNode(node, diagnosticCode: code);
    if (!waits) return;
    for (final argument
        in node.argumentList.arguments.whereType<NamedArgument>()) {
      if (_offWhileSaving(argument)) {
        rule.reportAtNode(
          argument,
          diagnosticCode: CatchReplacedPiecesRule.offWhileSaving,
        );
      }
    }
  }

  static bool _isLabel(InstanceCreationExpression node) =>
      node.argumentList.arguments.whereType<NamedArgument>().any(
        (argument) =>
            argument.name.lexeme == 'variant' &&
            argument.argumentExpression.toSource().endsWith('.labelAction'),
      );

  static final _handler = RegExp('^on[A-Z]');
  static final _saves = RegExp(
    r'^_?(?:busy|saving|sending|pending|submitting|deleting|removing|creating|working)$|(?:Busy|Saving|Sending|Pending|Submitting|Deleting|Removing|Creating|Working)$',
  );

  /// `onTap: saving ? null : open`, the other way round, or `enabled: !saving`.
  static bool _offWhileSaving(NamedArgument argument) {
    final name = argument.name.lexeme;
    final (condition, off) = switch (argument.argumentExpression) {
      ConditionalExpression(:final condition, thenExpression: NullLiteral())
          when _handler.hasMatch(name) =>
        (condition, true),
      ConditionalExpression(:final condition, elseExpression: NullLiteral())
          when _handler.hasMatch(name) =>
        (condition, false),
      final value when name == 'enabled' => (value, false),
      _ => (null, false),
    };
    if (condition == null) return false;
    final names = _Names(when: off);
    condition.accept(names);
    return names.found.any(_saves.hasMatch);
  }
}

/// The names a condition asks for: as they are, or with a `!` before them.
class _Names extends RecursiveAstVisitor<void> {
  _Names({required this.when});

  final bool when;
  final found = <String>{};
  bool _holds = true;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_holds == when) found.add(node.name);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    final not = node.operator.lexeme == '!';
    if (not) _holds = !_holds;
    super.visitPrefixExpression(node);
    if (not) _holds = !_holds;
  }

  /// Whether there is one at all says nothing of work that runs.
  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.leftOperand is NullLiteral || node.rightOperand is NullLiteral) {
      return;
    }
    super.visitBinaryExpression(node);
  }
}
