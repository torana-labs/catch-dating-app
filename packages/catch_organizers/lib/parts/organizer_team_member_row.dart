import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One person on an organizer's team: their face and name, a line such as
/// "You" or what they can do, and a badge on the owner.
class OrganizerTeamMemberRow extends StatelessWidget {
  const OrganizerTeamMemberRow({
    super.key,
    required this.host,
    required this.isOwner,
    this.detail,
    this.onTap,
  });

  final OrganizerHostProfile host;
  final bool isOwner;
  final String? detail;

  /// Null leaves the row inert, as for anyone who is not the owner.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: host.displayName,
    subtitle: detail,
    leading: CatchAvatar.system(
      size: CatchAvatarSize.md,
      name: host.displayName,
      imageUrl: host.avatarUrl,
    ),
    badge: isOwner
        ? CatchIndexRowBadge(
            label: context.l10n.hostOrganizerTeamRoleOwner,
            tone: CatchBadgeTone.warning,
          )
        : null,
    density: CatchIndexRowSize.regular,
    onTap: onTap,
    end: onTap == null ? const CatchRowEnd.none() : const CatchRowEnd.opens(),
  );
}
