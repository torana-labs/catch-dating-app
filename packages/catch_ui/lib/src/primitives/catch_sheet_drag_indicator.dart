import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

class CatchSheetDragIndicator extends StatelessWidget {
  const CatchSheetDragIndicator({
    super.key,
    this.width = CatchLayout.sheetGrabberWidth,
    this.height = CatchLayout.sheetGrabberHeight,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return Center(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: t.line2,
          borderRadius: BorderRadius.circular(CatchRadius.pill),
        ),
      ),
    );
  }
}
