import 'dart:async';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _boot(
  WidgetTester tester, {
  Future<bool> Function(Object?)? save,
}) async {
  final copy = catchFieldCopy(AppLocalizationsEn());
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: CatchFormList<Object?>(
          fieldCopy: copy,
          rows: [
            CatchFormSingleChoiceRow<Object?, String>(
              id: 'choice',
              icon: CatchIcons.person,
              label: 'Choice',
              values: const ['One', 'Two'],
              itemLabel: (v) => v,
              value: 'One',
              patchForValue: (v) => v,
            ),
            CatchFormTextRow<Object?>(
              id: 'text',
              icon: CatchIcons.person,
              label: 'Text',
              currentValue: 'Maya',
              validationCopy: copy.validation,
              patchForValue: (v) => v,
            ),
          ],
          onSave: save ?? (_) async => true,
          errorTextBuilder: (_, error) => 'Save failed',
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

CatchField<dynamic> _field(WidgetTester t, String title) =>
    t.widget<CatchField<dynamic>>(
      find.byWidgetPredicate((w) => w is CatchField && w.title == title),
    );
Future<void> _open(WidgetTester t, String title) async {
  await t.tap(find.text(title));
  await pumpFeatureUi(t);
}

Future<void> _change(WidgetTester t) async {
  await t.tap(find.text('Two'));
  await t.pump();
  // Long enough for the sheet to close; a save may still be turning.
  await pumpFeatureUiFor(t, const Duration(milliseconds: 500));
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await pumpFeatureUi(t);
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadCatchTestFonts);
  test('action navigation scanner distinguishes callback code from copy', () {
    expect(
      _navigationActions(
        "void f() { CatchField.action(onTap: () => context.pushNamed('chat')); }",
      ),
      hasLength(1),
    );
    expect(
      _navigationActions(
        "void f() { CatchField.nav(onTap: () => context.pushNamed('chat')); }",
      ),
      isEmpty,
    );
    expect(
      _navigationActions(
        "void f() { CatchField.action(body: 'context.pushNamed()', onTap: save); } // CatchField.action(onTap: () => context.go('/'))",
      ),
      isEmpty,
    );
  });
  test('app action rows do not directly navigate to routes', () {
    final violations = <String>[];
    // The shared pages, once lib/pages/ (#3094).
    for (final file in repoDirectory(
      'packages/catch_pages/lib',
    ).listSync(recursive: true, followLinks: false).whereType<File>()) {
      final path = file.path;
      if (!path.endsWith('.dart') ||
          path.endsWith('.g.dart') ||
          path.endsWith('.freezed.dart') ||
          path.contains('/generated/') ||
          path.contains('/design_fixtures/')) {
        continue;
      }
      for (final line in _navigationActions(file.readAsStringSync())) {
        violations.add('$path:$line');
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'Route destinations use CatchField.nav or navigate; action is non-navigation.',
    );
  });
  testWidgets('a choice closes the row that is open before its list', (
    t,
  ) async {
    await _boot(t);
    await _open(t, 'Text');
    expect(_field(t, 'Text').open, isTrue);
    await _open(t, 'Choice');
    expect(find.byType(CatchSheet), findsOneWidget);
    expect(_field(t, 'Text').open, isFalse);
    await _end(t);
  });
  testWidgets('a pick saves at once and stays without a refresh', (t) async {
    final saves = <Object?>[];
    await _boot(
      t,
      save: (patch) async {
        saves.add(patch);
        return true;
      },
    );
    await _open(t, 'Choice');
    await _change(t);
    expect(saves, ['Two']);
    expect(_field(t, 'Choice').status, CatchFieldStatus.saved);
    await pumpFeatureUiFor(t, CatchFieldTokens.savedStatusHold * 2);
    expect(_field(t, 'Choice').status, CatchFieldStatus.idle);
    expect(_field(t, 'Choice').body, 'Two');
    // The chosen one again changes nothing, so nothing is sent.
    await _open(t, 'Choice');
    await t.tap(
      find.descendant(of: find.byType(CatchSheet), matching: find.text('Two')),
    );
    await pumpFeatureUi(t);
    expect(saves, hasLength(1));
    await _end(t);
  });
  testWidgets('a pick that fails or is refused brings the saved one back', (
    t,
  ) async {
    var pending = Completer<bool>();
    await _boot(t, save: (_) => pending.future);
    await _open(t, 'Choice');
    await _change(t);
    expect(_field(t, 'Choice').status, CatchFieldStatus.saving);
    expect(_field(t, 'Choice').body, 'Two');
    pending.completeError(StateError('network failure'));
    await pumpFeatureUi(t);
    expect(find.text('Save failed'), findsOneWidget);
    expect(_field(t, 'Choice').body, 'One');

    pending = Completer<bool>();
    await _open(t, 'Choice');
    await _change(t);
    expect(find.text('Save failed'), findsNothing);
    pending.complete(false);
    await pumpFeatureUi(t);
    expect(_field(t, 'Choice').status, CatchFieldStatus.idle);
    expect(_field(t, 'Choice').body, 'One');
    await _end(t);
  });
  testWidgets('choice can be disposed during an in-flight save', (t) async {
    final pending = Completer<bool>();
    await _boot(t, save: (_) => pending.future);
    await _open(t, 'Choice');
    await _change(t);
    await _end(t);
    pending.complete(true);
    await pumpFeatureUi(t);
    expect(t.takeException(), isNull);
  });
  testWidgets('Clear takes the choice out', (t) async {
    final saves = <Object?>[];
    await _boot(
      t,
      save: (patch) async {
        saves.add(patch);
        return true;
      },
    );
    await _open(t, 'Choice');
    await t.tap(find.text('Clear'));
    await pumpFeatureUi(t);
    expect(saves, [null]);
    await pumpFeatureUiFor(t, CatchFieldTokens.savedStatusHold * 2);
    // An empty row asks to be filled, and its list has nothing to clear.
    await _open(t, 'Add choice');
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
    await _end(t);
  });
}

// Deliberately narrow syntax check: indirect callbacks require semantic review.
List<int> _navigationActions(String source) {
  final visitor = _ActionVisitor(source);
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.lines;
}

class _ActionVisitor extends RecursiveAstVisitor<void> {
  _ActionVisitor(this.source);
  final String source;
  final lines = <int>[];

  void _check(AstNode node, ArgumentList arguments) {
    final head = source
        .substring(node.offset, arguments.offset)
        .replaceFirst(RegExp(r'^(const|new)\s+'), '')
        .trim();
    if (!RegExp(r'^CatchField(?:<.*>)?\.action$').hasMatch(head)) return;
    for (final argument in arguments.arguments.whereType<NamedArgument>()) {
      if (argument.name.lexeme != 'onTap') continue;
      final routes = _RouteVisitor();
      argument.argumentExpression.accept(routes);
      if (routes.found) {
        lines.add('\n'.allMatches(source.substring(0, node.offset)).length + 1);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(node, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(node, node.argumentList);
    super.visitMethodInvocation(node);
  }
}

class _RouteVisitor extends RecursiveAstVisitor<void> {
  bool found = false;
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target?.toSource() == 'context' &&
        {'go', 'goNamed', 'push', 'pushNamed'}.contains(node.methodName.name)) {
      found = true;
    }
    super.visitMethodInvocation(node);
  }
}
