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

/// What opens a page, a dialog or a sheet with a look or a movement of its
/// own, and the kit files that may: the kit opens each as the phone does.
const _kit = 'packages/catch_ui/lib/src/components';
const _rawPresenters = {
  'showModalBottomSheet': '$_kit/catch_sheet.dart',
  'showCupertinoModalPopup': '$_kit/catch_adaptive_picker.dart',
  'showDialog': '$_kit/catch_dialog.dart',
  'showCupertinoDialog': '$_kit/catch_dialog.dart',
  'showBottomSheet': null,
  'BottomSheet': null,
  'showGeneralDialog': null,
  'PageRouteBuilder': null,
  'CustomTransitionPage': null,
  'Hero': null,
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
    if (_rawPresenters.containsKey(name) && _rawPresenters[name] != path) {
      failures.add('$path: raw $name');
    }
    if (!_hostRoots.any(path.startsWith)) return;
    final type = target ?? name;
    if (type == 'CatchButton') {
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
              '$path: a sheet draws its own buttons: pass primary and secondary to CatchSheet.sections',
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
      'packages/catch_pages/lib',
      'packages/catch_ui/lib',
      'packages/platform/lib',
      'apps/host/lib',
      'apps/consumer/lib',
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
      'void f() { showDialog<bool>(context: c, builder: b); }',
      'final a = CustomTransitionPage<void>(child: child, transitionsBuilder: t);',
      'final a = Hero(tag: tag, child: child);',
      'void f() { BottomSheet(onClosing: f, builder: b); }',
      'void f() { const BottomSheet(onClosing: f, builder: b); }',
      'final a = CatchSheet.page(footer: CatchButton(label: save, onPressed: save), child: child);',
      'final a = CatchSheet.page(footer: Column(children: [CatchButton(label: save, onPressed: save)]), child: child);',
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
      final a = CatchSheet.contained(child: child);
      final b = const CatchSheet.contained(child: child);
      final c = CatchSheet.sections([chips], title: 'Filter', secondary: CatchDockAction(label: done, onPressed: close));
    '''),
      isEmpty,
    );
  });
}
