import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:material_ui/material_ui.dart';

class CatchStatusIndicator extends StatelessWidget implements CatchRowLead {
  const CatchStatusIndicator({
    super.key,
    this.color,
    this.size = CatchLayout.badgeMdDotExtent,
  });

  final Color? color;
  final double size;

  @override
  double? get leadExtent => null;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color ?? CatchTokens.of(context).primary,
      shape: BoxShape.circle,
    ),
    child: SizedBox.square(dimension: size),
  );
}
