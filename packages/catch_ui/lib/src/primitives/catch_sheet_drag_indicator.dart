import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

class CatchSheetDragIndicator extends StatelessWidget {
  const CatchSheetDragIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return Center(
      child: Container(
        width: CatchLayout.sheetGrabberWidth,
        height: CatchLayout.sheetGrabberHeight,
        decoration: BoxDecoration(
          color: t.line2,
          borderRadius: BorderRadius.circular(CatchRadius.pill),
        ),
      ),
    );
  }
}
