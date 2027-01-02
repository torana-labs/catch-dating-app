import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// Ways of building a page that every page has left, so that none comes back:
/// a row drawn by a field, a date in an order of its own, and a picture of a
/// copied page. `tool/ui_capture/audit/old_ways.json` counts the ways some
/// pages still use; one that reaches zero moves here.
class CatchReplacedPiecesRule extends MultiAnalysisRule {
  CatchReplacedPiecesRule()
    : super(
        name: 'catch_replaced_pieces_rule',
        description: 'Keeps pages off the ways they have all left.',
      );

  static const fieldRow = LintCode(
    'catch_field_draws_no_page_row',
    'A row that opens something is a CatchLinkRow, a switch a CatchSettingRow and something to read a CatchFactRow. A CatchField is for entering a value.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const ownDate = LintCode(
    'catch_dates_are_day_first',
    'Write the date with AppTimeFormatters: every date in the apps is day first, such as Sat 12 Dec or 12 Dec 2026.',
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
    fieldRow,
    ownDate,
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
    final page = !capture && path.contains('/lib/') && !_hasOwnDrawing(context);
    if (!capture && !page) return;
    registry.addInstanceCreationExpression(
      this,
      _Visitor(
        this,
        capture: capture,
        // The one place that says how the apps write a date.
        dates:
            page &&
            !path.endsWith('/packages/platform/lib/time/time_formatters.dart'),
      ),
    );
  }

  /// The kit draws its own parts, and its gallery shows each of them.
  static bool _hasOwnDrawing(RuleContext context) {
    final library = context.libraryElement?.uri;
    return library?.scheme == 'package' &&
        (library!.path.startsWith('catch_ui/') ||
            library.path.startsWith('widgetbook_workspace/'));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, {required this.capture, required this.dates});

  final CatchReplacedPiecesRule rule;
  final bool capture;
  final bool dates;

  static const _fieldRows = <String>{
    'read', 'content', 'nav', 'action', 'toggle', 'sortable', //
  };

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
      'CatchField' when kit && !capture && _fieldRows.contains(name) =>
        CatchReplacedPiecesRule.fieldRow,
      'DateFormat'
          when dates &&
              library.startsWith('package:intl/') &&
              (name == 'new' || _monthFirst.hasMatch(name)) =>
        CatchReplacedPiecesRule.ownDate,
      _ => null,
    };
    if (code != null) rule.reportAtNode(node, diagnosticCode: code);
  }
}
