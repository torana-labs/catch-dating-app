import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/tab_copy.dart';
import 'package:catch_host_app/organizer/team/access_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows a host whose owner has not let them use it: what they
/// can't do and who to ask for which switch. With no [permission] the screen
/// is the owner's alone. While what they can do is still being read it only
/// says it is loading.
class OrganizerLockedBody extends StatelessWidget {
  const OrganizerLockedBody({super.key, required this.member, this.permission});

  final OrganizerMember member;
  final OrganizerPermission? permission;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final permission = this.permission;
    return CatchPageBody(
      child: permission != null && member.pending
          ? const CatchLoadingIndicator()
          : CatchEmptyState(
              icon: CatchIcons.locked,
              title: permission == null
                  ? l10n.hostOrganizerLockedOwnerTitle
                  : l10n.hostOrganizerLockedTitle(permission),
              message: permission == null
                  ? l10n.hostOrganizerLockedOwnerBody(owner: member.ownerName)
                  : l10n.hostOrganizerLockedBody(
                      owner: member.ownerName,
                      permission: l10n.hostOrganizerAccessName(permission),
                    ),
            ),
    );
  }
}

/// A bottom tab a host can't use yet: the tab stays where it is and says who
/// to ask.
class OrganizerLockedTab extends StatelessWidget {
  const OrganizerLockedTab({
    super.key,
    required this.title,
    required this.member,
    required this.permission,
  });

  final String title;
  final OrganizerMember member;
  final OrganizerPermission permission;

  @override
  Widget build(BuildContext context) => CatchScreen.fixed(
    topBar: CatchTopBar(variant: CatchTopBarVariant.tabHome, title: title),
    body: Center(
      child: OrganizerLockedBody(member: member, permission: permission),
    ),
  );
}
