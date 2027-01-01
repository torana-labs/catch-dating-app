part of '../event_success_companion_screen.dart';

class PeopleTokenRow extends StatelessWidget {
  const PeopleTokenRow({
    super.key,
    required this.loading,
    required this.loadingLabel,
    required this.profiles,
  });

  final bool loading;
  final String loadingLabel;
  final List<PublicProfile> profiles;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      wrap: true,
      gap: CatchStackGap.g16,
      children: [
        if (loading)
          CatchText(loadingLabel, variant: CatchTextVariant.bodySmall)
        else
          for (final profile in profiles)
            CatchStack(
              gap: CatchStackGap.g6,
              align: CatchStackAlign.center,
              children: [
                CatchAvatar.system(
                  size: CatchAvatarSize.lg,
                  name: profile.name,
                  // A color from the name could be the card's own.
                  color: CatchAvatarColor.ink,
                ),
                CatchText(profile.name, variant: CatchTextVariant.labelAction),
              ],
            ),
      ],
    );
  }
}
