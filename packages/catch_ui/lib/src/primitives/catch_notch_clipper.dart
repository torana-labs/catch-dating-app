// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Leaves a round gap in what it clips, so a mark in the corner stands clear of
/// it. What is behind shows through, whatever its colour: a page, a grey box or
/// a pressed row. A ring painted in one colour matches only one of them.
///
/// [notchOf] places the gap in a child of the given size. The child may draw
/// outside its own box, as a shadow or a second mark does.
class CatchNotchClipper extends CustomClipper<Path> {
  const CatchNotchClipper(this.notchOf);

  final Rect Function(Size size) notchOf;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect((Offset.zero & size).inflate(size.longestSide))
    ..addOval(notchOf(size));

  @override
  bool shouldReclip(CatchNotchClipper oldClipper) =>
      oldClipper.notchOf != notchOf;
}
