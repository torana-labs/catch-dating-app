import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ticket screen's shape while the booked event loads: a title, the
/// ticket and the two actions under it.
class PaymentConfirmationLoadingScreen extends StatelessWidget {
  const PaymentConfirmationLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchRoot(
      child: CatchScreen(
        body: CatchPageBody(
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              CatchSkeleton.text(width: CatchLayout.skeletonTextTitleWidth),
              CatchSkeleton.card(),
              CatchSkeleton.card(height: CatchButtonTokens.largeHeight),
            ],
          ),
        ),
      ),
    );
  }
}
