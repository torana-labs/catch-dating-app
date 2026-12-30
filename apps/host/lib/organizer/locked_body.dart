import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/team/permission_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows a host whose owner has not let them use it: what they
/// can't do and who to ask for which switch. With no [permission] the screen
/// is the owner's alone.
///
/// While what they can do is still being read this is an outline, and when it
/// could not be read it says so: neither is a no from the owner.
class OrganizerLockedBody extends StatelessWidget {
  const OrganizerLockedBody({super.key, required this.member, this.permission});

  final OrganizerMember member;
  final OrganizerPermission? permission;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final permission = this.permission;
    if (permission != null) {
      if (member.pending) {
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      }
      if (member.failedAccess case (:final error, :final onRetry)?) {
        return CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedYourAccess,
          context: AppErrorContext.organizer,
          onRetry: onRetry,
        );
      }
    }
    return CatchPageBody.screen(
      child: CatchEmptyState.because(
        CatchEmptyReason.locked(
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
        icon: CatchIcons.locked,
      ),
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
  Widget build(BuildContext context) => CatchScreen(
    topBar: CatchTopBar(variant: CatchTopBarVariant.tabHome, title: title),
    body: OrganizerLockedBody(member: member, permission: permission),
  );
}
