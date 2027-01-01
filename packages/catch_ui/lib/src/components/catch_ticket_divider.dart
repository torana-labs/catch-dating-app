import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_ticket_perforation_painter.dart';
import 'package:material_ui/material_ui.dart';

/// Ticket perforation aligned to the notch geometry of its containing ticket.
///
/// Unlike a continuous section rule, the dashed line stops inside the notches.
class CatchTicketDivider extends StatelessWidget {
  const CatchTicketDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return SizedBox(
      height: CatchLayout.eventTicketDividerHeight,
      child: CustomPaint(
        painter: CatchTicketPerforationPainter(lineColor: t.line2),
      ),
    );
  }
}
