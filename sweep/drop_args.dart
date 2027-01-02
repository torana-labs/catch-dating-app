// Lists or removes named arguments of named calls, by reading Dart's syntax.
// dart --packages=<checkout>/.dart_tool/package_config.json drop_args.dart <checkout> <plan.json> [--write] [folder…]
// plan: {"drop": {"CatchChoiceRow": ["contract"]}, "keep": {"path:line-text-part": …}}
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

void main(List<String> args) {
  final root = args[0];
  final plan = jsonDecode(File(args[1]).readAsStringSync()) as Map<String, dynamic>;
  final write = args.contains('--write');
  final folders = args.skip(2).where((a) => !a.startsWith('--')).toList();
  final drop = <String, Set<String>>{
    for (final e in (plan['drop'] as Map<String, dynamic>).entries)
      e.key: {...(e.value as List).cast<String>()},
  };
  // Calls left alone: a piece of the argument's own text.
  final keep = ((plan['keep'] as List?) ?? const []).cast<String>();
  var places = 0;
  var files = 0;
  for (final folder in folders) {
    final dir = Directory('$root/$folder');
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('/.dart_tool/') || f.path.contains('/build/') || f.path.contains('/generated/') || f.path.endsWith('.g.dart') || f.path.endsWith('.freezed.dart')) continue;
      final source = f.readAsStringSync();
      if (!drop.values.expand((v) => v).any((a) => source.contains('$a:'))) continue;
      final unit = parseString(content: source, path: f.path, throwIfDiagnostics: false);
      final found = <(int, int, String)>[];
      unit.unit.accept(_Calls((name, list) {
        final names = <String>{
          ...?drop[name],
          for (final e in drop.entries)
            if (e.key.endsWith('*') && name.startsWith(e.key.substring(0, e.key.length - 1))) ...e.value,
        };
        if (names.isEmpty) return;
        for (final a in list.arguments) {
          if (a is! NamedArgument || !names.contains(a.name.lexeme)) continue;
          final text = a.argumentExpression.toSource();
          final rel = f.path.substring(root.length + 1);
          final line = unit.lineInfo.getLocation(a.offset).lineNumber;
          if (keep.any((k) => '$rel|$name|${a.name.lexeme}|$text'.contains(k))) {
            stdout.writeln('KEPT\t$name\t${a.name.lexeme}\t$rel:$line\t$text');
            continue;
          }
          var start = a.offset;
          final comment = a.beginToken.precedingComments;
          var said = '';
          if (comment != null) {
            Token? c = comment;
            final words = <String>[];
            while (c != null) { words.add(c.lexeme); c = c.next; }
            said = words.join(' ');
            start = comment.offset;
          }
          var end = a.end;
          final next = a.endToken.next!;
          if (next.type == TokenType.COMMA) {
            end = next.end;
            // A comment at the end of the same line goes with the argument.
            final after = next.next!.precedingComments;
            if (after != null && !source.substring(end, after.offset).contains('\n')) {
              said = '$said ${after.lexeme}';
              end = after.end;
            }
            while (end < source.length && ' \n\t'.contains(source[end])) end++;
          }
          found.add((start, end, ''));
          places++;
          stdout.writeln('$name\t${a.name.lexeme}\t$rel:$line\t$text${said.isEmpty ? '' : '\t$said'}');
        }
      }));
      if (found.isEmpty) continue;
      files++;
      if (write) {
        found.sort((a, b) => b.$1.compareTo(a.$1));
        var out = source;
        for (final (s, e, _) in found) out = out.replaceRange(s, e, '');
        f.writeAsStringSync(out);
      }
    }
  }
  stdout.writeln('$places places in $files files${write ? ', written' : ''}');
}

class _Calls extends RecursiveAstVisitor<void> {
  _Calls(this.onCall);
  final void Function(String name, ArgumentList arguments) onCall;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target?.toSource();
    onCall([if (target != null) target.replaceAll(RegExp('<.*>'), ''), node.methodName.name].join('.'), node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    onCall(node.constructorName.toSource().replaceAll(RegExp('<.*>'), ''), node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    onCall(node.function.toSource().replaceAll(RegExp('<.*>'), ''), node.argumentList);
    super.visitFunctionExpressionInvocation(node);
  }
}
