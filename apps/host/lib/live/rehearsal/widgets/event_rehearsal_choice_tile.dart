import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A destination with its explanation attached, rather than a field value
/// squeezed into a trailing lane. All copy wraps at its natural height: the
/// title above its explanation, a chevron (or the disclosure state) at the
/// end, and the whole row pressable.
class EventRehearsalChoiceTile extends StatelessWidget {
  const EventRehearsalChoiceTile({
    super.key,
    required this.title,
    required this.description,
    required this.onTap,
    this.expanded,
    this.icon,
  });

  final String title;
  final String description;
  final VoidCallback? onTap;
  final bool? expanded;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    expanded: expanded,
    child: CatchSurface(
      block: CatchSurfaceBlock.plain,
      onPress: onTap,
      child: Padding(
        padding: CatchInsets.tileVertical,
        child: CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g16,
          align: CatchStackAlign.start,
          children: [
            if (icon case final icon?) CatchIcon(icon),
            Expanded(
              child: CatchStack(
                gap: CatchStackGap.g8,
                children: [
                  CatchText(title, variant: CatchTextVariant.titleRow),
                  CatchText(
                    description,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
            ),
            switch (expanded) {
              null => const CatchDisclosureIcon(),
              true => CatchIcon(CatchIcons.collapse),
              false => CatchIcon(CatchIcons.expand),
            },
          ],
        ),
      ),
    ),
  );
}
