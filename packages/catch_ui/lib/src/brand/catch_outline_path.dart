// catch_ui: internal
import 'dart:ui';

/// Reads a generated brand outline (tool/branding/build_wordmark.py): absolute
/// M, L, Q, C and Z commands.
Path parseCatchOutline(String data) {
  final tokens = RegExp(
    r'[MLQCZ]|-?[\d.]+',
  ).allMatches(data).map((match) => match[0]!).toList();
  final path = Path();
  var index = 0;
  double next() => double.parse(tokens[index++]);
  var command = '';
  while (index < tokens.length) {
    if (RegExp('[MLQCZ]').hasMatch(tokens[index])) command = tokens[index++];
    switch (command) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), next(), next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
      case 'Z':
        path.close();
      default:
        throw FormatException('Unexpected outline command $command.');
    }
  }
  return path;
}
