// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/patterns/catch_skeleton.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_block.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// What `CatchSkeleton.page` draws. Its rows are the section's own.
class CatchSkeletonPageLayout extends StatelessWidget {
  const CatchSkeletonPageLayout({super.key, required this.shape});

  final CatchSkeletonBlock shape;

  @override
  Widget build(BuildContext context) => switch (shape) {
    CatchSkeletonBlock.rows => const CatchSection.loading(rows: 7),
    CatchSkeletonBlock.table => const CatchSection.loading(rows: 9),
    CatchSkeletonBlock.cards => CatchStack(
      gap: CatchStackGap.section,
      children: [
        for (var card = 0; card < 2; card++)
          CatchStack(
            gap: CatchStackGap.g8,
            align: CatchStackAlign.start,
            children: [
              CatchSkeleton.card(height: CatchLayout.skeletonPictureHeight),
              FractionallySizedBox(
                widthFactor: 0.55,
                child: CatchSkeleton.text(),
              ),
              FractionallySizedBox(
                widthFactor: 0.35,
                child: CatchSkeleton.text(),
              ),
            ],
          ),
      ],
    ),
    CatchSkeletonBlock.chat => CatchStack(
      gap: CatchStackGap.g16,
      children: [
        for (final (mine, width) in const [
          (false, 0.6),
          (true, 0.5),
          (false, 0.7),
          (true, 0.4),
          (false, 0.5),
        ])
          Align(
            alignment: mine
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: width,
              child: CatchSkeleton.box(
                height: CatchLayout.skeletonBubbleHeight,
                radius: CatchRadius.lg,
              ),
            ),
          ),
      ],
    ),
    CatchSkeletonBlock.numbers => CatchStack(
      gap: CatchStackGap.section,
      children: [
        Row(
          spacing: CatchSpacing.s2,
          children: [
            for (var tile = 0; tile < 2; tile++)
              Expanded(
                child: CatchSkeleton.card(
                  height: CatchLayout.skeletonTileHeight,
                ),
              ),
          ],
        ),
        const CatchSection.loading(rows: 4),
      ],
    ),
    CatchSkeletonBlock.detail => CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          align: CatchStackAlign.start,
          children: [
            FractionallySizedBox(widthFactor: 0.6, child: CatchSkeleton.text()),
            FractionallySizedBox(
              widthFactor: 0.85,
              child: CatchSkeleton.text(),
            ),
          ],
        ),
        const CatchSection.loading(rows: 3),
        const CatchSection.loading(rows: 3),
      ],
    ),
    CatchSkeletonBlock.form => CatchStack(
      gap: CatchStackGap.g16,
      children: [
        for (var field = 0; field < 5; field++)
          CatchStack(
            gap: CatchStackGap.g8,
            align: CatchStackAlign.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.3,
                child: CatchSkeleton.text(),
              ),
              CatchSkeleton.card(height: CatchLayout.skeletonFieldHeight),
            ],
          ),
      ],
    ),
    CatchSkeletonBlock.photos => CatchStack(
      gap: CatchStackGap.g8,
      children: [
        for (var row = 0; row < 4; row++)
          Row(
            spacing: CatchSpacing.s2,
            children: [
              for (var photo = 0; photo < 3; photo++)
                Expanded(
                  child: CatchSkeleton.card(
                    height: CatchLayout.skeletonPhotoHeight,
                  ),
                ),
            ],
          ),
      ],
    ),
    CatchSkeletonBlock.map => CatchSkeleton.card(
      height: CatchLayout.skeletonMapHeight,
    ),
  };
}
