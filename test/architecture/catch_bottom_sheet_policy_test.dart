import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:flutter_test/flutter_test.dart';

const _hostRoots = [
  'apps/host/lib/',
  // The guest companion keeps the sheet policy it had beside live mode.
  'apps/consumer/lib/companion/',
];
const _rawPresenters = {
  'showModalBottomSheet',
  'showBottomSheet',
  'showCupertinoModalPopup',
  'BottomSheet',
};

List<String> _violations(String path, String source) {
  final visitor = _SheetPolicy(path);
  parseString(content: source).unit.accept(visitor);
  return visitor.failures;
}

class _SheetPolicy extends RecursiveAstVisitor<void> {
  _SheetPolicy(this.path);
  final String path;
  final failures = <String>[];

  void _check(
    String name,
    String? target,
    String? constructor,
    ArgumentList arguments,
  ) {
    final sharedPresenter =
        path == 'packages/catch_ui/lib/src/components/catch_sheet.dart';
    final nativePicker =
        path ==
        'packages/catch_ui/lib/src/components/catch_adaptive_picker.dart';
    if (_rawPresenters.contains(name) &&
        !(sharedPresenter && name == 'showModalBottomSheet') &&
        !(nativePicker && name == 'showCupertinoModalPopup')) {
      failures.add('$path: raw $name');
    }
    if (!_hostRoots.any(path.startsWith)) return;
    final type = target ?? name;
    final recipe = constructor ?? (target == null ? null : name);
    if (type == 'CatchButton' && recipe != 'sheet') {
      AstNode? ancestor = arguments.parent?.parent;
      while (ancestor != null) {
        if (ancestor is NamedArgument && ancestor.name.lexeme == 'footer') {
          final owner = ancestor.parent?.parent;
          // A contained Sheet's footer pairs a primary with quiet or danger
          // actions of the system Sheet; the role rule is for pushed sheets.
          final isSheet =
              owner is MethodInvocation &&
                  owner.target?.toSource() == 'CatchSheet' &&
                  owner.methodName.name != 'contained' ||
              owner is InstanceCreationExpression &&
                  owner.constructorName.type.name.lexeme == 'CatchSheet' &&
                  owner.constructorName.name?.name != 'contained';
          if (isSheet) {
            failures.add(
              '$path: sheet footer actions must declare their semantic role with CatchButton.sheet',
            );
          }
          break;
        }
        ancestor = ancestor.parent;
      }
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(
      node.methodName.name,
      node.target?.toSource(),
      null,
      node.argumentList,
    );
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(
      node.constructorName.type.name.lexeme,
      null,
      node.constructorName.name?.name,
      node.argumentList,
    );
    super.visitInstanceCreationExpression(node);
  }
}

void main() {
  test('production sheets use shared presenters and Host composition', () {
    final failures = <String>[];
    var hostSheets = 0;
    for (final root in [
      // The shared pages, once lib/pages/ (#3094).
      'packages/catch_pages/lib',
      'packages/catch_ui/lib',
      // Live assistance, rehearsal and the guest companion moved out of lib/
      // and keep the scan they had there.
      'apps/host/lib/live',
      'apps/consumer/lib/companion',
    ]) {
      for (final entity in Directory(root).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final source = entity.readAsStringSync();
        failures.addAll(_violations(path, source));
        if (_hostRoots.any(path.startsWith)) {
          hostSheets += 'CatchSheet.'.allMatches(source).length;
        }
      }
    }
    expect(
      hostSheets,
      greaterThan(0),
      reason: 'The Host scan must not pass vacuously.',
    );
    expect(failures, isEmpty);
  });

  test('policy rejects raw presenters and footers without a role', () {
    for (final source in [
      'void f() { showModalBottomSheet(context: c, builder: b); }',
      'void f() { material.showModalBottomSheet(context: c, builder: b); }',
      'void f() { Scaffold.of(c).showBottomSheet(b); }',
      'void f() { showCupertinoModalPopup(context: c, builder: b); }',
      'void f() { BottomSheet(onClosing: f, builder: b); }',
      'void f() { const BottomSheet(onClosing: f, builder: b); }',
      'final a = CatchSheet.standard(footer: CatchButton(label: save, onPressed: save), child: child);',
      'final a = CatchSheet.standard(footer: Column(children: [CatchButton(label: save, onPressed: save)]), child: child);',
    ]) {
      expect(
        _violations('apps/host/lib/example.dart', source),
        isNotEmpty,
        reason: source,
      );
    }
    expect(
      _violations('apps/host/lib/example.dart', '''
      // showModalBottomSheet is forbidden; mentioning it is not a call.
      void f() { showCatchBottomSheet(context: c, builder: b); }
      final a = CatchSheet.standard(child: child);
      final b = const CatchSheet.standard(child: child);
      final d = CatchSheet.standard(footer: CatchButton.sheet(role: CatchButtonEmphasis.commit, label: save, onPressed: save), child: child);
      final c = CatchSheet.sections([chips], title: 'Filter', secondary: CatchDockAction(label: done, onPressed: close));
    '''),
      isEmpty,
    );
  });
}
