import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The live companion's one colored card. It holds the thing itself: the
/// person to find, the question to ask, the group or the next partner. What
/// the guest does about it goes in a tile below.
class CompanionMomentSurface extends StatelessWidget {
  const CompanionMomentSurface({
    super.key,
    required this.color,
    this.kicker,
    required this.title,
    this.titleVariant = CatchTextVariant.displayLg,
    this.body,
    this.privacyLine,
    this.child,
  });

  final CatchSurfaceColor color;

  /// A fact the title leaves out, on one line above it: the stage of a live
  /// step, "Question 2 of 5", or a round and its time. Never the moment's name.
  final String? kicker;
  final String title;

  /// A title that is a whole sentence, such as a prompt, takes a smaller one.
  final CatchTextVariant titleVariant;
  final String? body;

  /// Who can see this, at the foot of the card. Null says nothing.
  final String? privacyLine;

  /// What belongs to the title: faces, rows or the countdown.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: color,
      child: CatchStack(
        children: [
          CatchStack(
            gap: CatchStackGap.g6,
            children: [
              if (kicker case final kicker?)
                CatchText(kicker, variant: CatchTextVariant.labelKicker),
              CatchText(title, variant: titleVariant),
              if (body case final body?) CatchText(body),
            ],
          ),
          ?child,
          if (privacyLine case final privacyLine?)
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              children: [
                CatchIcon(CatchIcons.locked, size: CatchIconSize.xs),
                Expanded(
                  child: CatchText(
                    privacyLine,
                    variant: CatchTextVariant.bodySmall,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
