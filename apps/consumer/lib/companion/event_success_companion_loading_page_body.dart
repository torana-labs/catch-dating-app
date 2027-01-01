import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guide while it loads, in the shape every moment has: the card that
/// leads, and the tile with what the guest can do.
class EventSuccessCompanionLoadingPageBody extends StatelessWidget {
  const EventSuccessCompanionLoadingPageBody({super.key});

  @override
  Widget build(BuildContext context) {
    return const CatchPageBody.screen(
      lane: CatchPageBodySize.reading,
      child: CatchSkeleton.content(
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchSurface(
              padding: CatchSurfacePadding.lg,
              child: CatchStack(
                children: [
                  CatchStack(
                    gap: CatchStackGap.g6,
                    children: [
                      CatchText(
                        CatchSkeleton.sampleContextText,
                        variant: CatchTextVariant.labelKicker,
                      ),
                      CatchText(
                        CatchSkeleton.sampleRecordTitle,
                        variant: CatchTextVariant.displayLg,
                      ),
                      CatchText(CatchSkeleton.sampleDescriptionText),
                    ],
                  ),
                  CatchText(
                    CatchSkeleton.sampleSupportingText,
                    variant: CatchTextVariant.bodySmall,
                  ),
                ],
              ),
            ),
            CatchSurface(
              child: CatchText(
                CatchSkeleton.sampleMetadataText,
                variant: CatchTextVariant.titleRow,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
