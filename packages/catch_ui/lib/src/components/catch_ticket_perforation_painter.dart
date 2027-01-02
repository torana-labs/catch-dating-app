import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

class CatchTicketPerforationPainter extends CustomPainter {
  const CatchTicketPerforationPainter({required this.lineColor});

  final Color lineColor;

  static const _dashWidth = 5.0;
  static const _dashGap = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = CatchStroke.hairline
      ..style = PaintingStyle.stroke;
    const inset = CatchLayout.ticketPerforationInset;
    var x = inset;
    final lineEnd = size.width - inset;
    while (x < lineEnd) {
      canvas.drawLine(Offset(x, y), Offset(x + _dashWidth, y), linePaint);
      x += _dashWidth + _dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant CatchTicketPerforationPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}
