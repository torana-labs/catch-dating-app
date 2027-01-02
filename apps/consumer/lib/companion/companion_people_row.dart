import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The people a guest is with, as faces with their names.
class CompanionPeopleRow extends StatelessWidget {
  const CompanionPeopleRow({
    super.key,
    required this.loading,
    required this.profiles,
  });

  final bool loading;
  final List<PublicProfile> profiles;

  @override
  Widget build(BuildContext context) {
    return CatchSkeleton.content(
      enabled: loading,
      child: CatchStack(
        direction: CatchStackDirection.row,
        wrap: true,
        children: [
          for (final (name, imageUrl)
              in loading
                  ? List.filled(3, ('Name', null))
                  : [
                      for (final profile in profiles)
                        (profile.name, profile.primaryPhotoThumbnailUrl),
                    ])
            Column(
              spacing: CatchSpacing.s1,
              children: [
                CatchAvatar.system(
                  size: CatchAvatarSize.lg,
                  name: name,
                  imageUrl: imageUrl,
                  // A color from the name could be the card's own.
                  color: CatchAvatarColor.ink,
                ),
                CatchText(name, variant: CatchTextVariant.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}
