import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The page after an event while it loads: its title and its people.
class EventRecapSkeleton extends StatelessWidget {
  const EventRecapSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.screen(
      children: [
        CatchSkeleton.content(
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText(
                l10n.afterEventStayInTouchTitle,
                variant: CatchTextVariant.labelKicker,
              ),
              CatchText(
                l10n.afterEventTitle,
                variant: CatchTextVariant.pageTitle,
              ),
              CatchText(
                l10n.afterEventRatingPrivacy,
                variant: CatchTextVariant.bodySmall,
              ),
            ],
          ),
        ),
        CatchSection(
          title: l10n.afterEventStayInTouchTitle,
          children: const [EventRecapPeopleSkeleton()],
        ),
      ],
    );
  }
}

/// The people from an event while their profiles load.
class EventRecapPeopleSkeleton extends StatelessWidget {
  const EventRecapPeopleSkeleton({super.key});

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: CatchStack(
      gap: CatchStackGap.none,
      children: [
        for (var index = 0; index < 3; index += 1)
          CatchIndexRow(
            leading: CatchAvatar.system(size: CatchAvatarSize.sm),
            title: CatchSkeleton.sampleRecordTitle,
            subtitle: CatchSkeleton.sampleDateText,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    ),
  );
}
