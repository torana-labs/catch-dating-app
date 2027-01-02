import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/team/permission_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows a host whose owner has not let them use it: what they
/// can't do and who to ask for which switch. With no [permission] the screen
/// is the owner's alone. While what they can do is still being read it is the
/// shape of a page, loading.
class OrganizerLockedBody extends StatelessWidget {
  const OrganizerLockedBody({super.key, required this.member, this.permission});

  final OrganizerMember member;
  final OrganizerPermission? permission;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final permission = this.permission;
    return CatchDataBody<int>(
      data: permission != null && member.pending
          ? const CatchData.loading()
          : CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.locked,
                title: permission == null
                    ? l10n.hostOrganizerLockedOwnerTitle
                    : permission.lockedTitle(l10n),
                message: permission == null
                    ? l10n.hostOrganizerLockedOwnerBody(owner: member.ownerName)
                    : l10n.hostOrganizerLockedBody(
                        owner: member.ownerName,
                        permission: permission.switchName(l10n),
                      ),
              ),
            ),
      sample: 4,
      sectionsBuilder: (rows) => [
        CatchSection(
          children: [
            for (var row = 0; row < rows; row += 1)
              const CatchFactRow(
                label: CatchSkeleton.sampleRecordTitle,
                value: null,
              ),
          ],
        ),
      ],
    );
  }
}

/// A bottom tab a host can't use yet: the tab stays where it is and says who
/// to ask.
class OrganizerLockedTabScreen extends StatelessWidget {
  const OrganizerLockedTabScreen({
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
