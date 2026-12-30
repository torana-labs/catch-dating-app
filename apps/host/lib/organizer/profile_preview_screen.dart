import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the host's profile as guests see it.
Future<void> openHostProfilePreview(
  BuildContext context, {
  required HostProfile profile,
  required List<Organizer> organizers,
}) => Navigator.of(context).push<void>(
  // page-route: in-place -- takes the profile and organizers Settings read.
  MaterialPageRoute<void>(
    builder: (_) =>
        HostProfilePreviewScreen(profile: profile, organizers: organizers),
  ),
);

/// The host's own professional profile as guests see it: the photo, name,
/// role, status and bio, and the organizers they host with their role in
/// each. It reads nothing; Settings passes the profile and organizers.
class HostProfilePreviewScreen extends StatelessWidget {
  const HostProfilePreviewScreen({
    super.key,
    required this.profile,
    required this.organizers,
  });

  final HostProfile profile;
  final List<Organizer> organizers;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final role = profile.roleTitle?.trim();
    final bio = profile.bio?.trim();
    final hosted = CatchFilled.of([
      for (final organizer in organizers)
        if (organizer.isHostedBy(profile.uid)) organizer,
    ]);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-profile-preview-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          kicker: l10n.hostOrganizerSettingsTitle,
          title: l10n.hostOrganizerSettingsProfileTitle,
        ),
        body: CatchPageBody.screen(
          child: CatchStack(
            gap: CatchStackGap.g16,
            children: [
              CatchStack(
                gap: CatchStackGap.g8,
                align: CatchStackAlign.center,
                children: [
                  CatchAvatar.system(
                    size: CatchAvatarSize.xl,
                    name: profile.displayName,
                    imageUrl: profile.avatarUrl,
                  ),
                  CatchText(
                    profile.displayName,
                    variant: CatchTextVariant.displaySm,
                    align: TextAlign.center,
                  ),
                  if (role != null && role.isNotEmpty)
                    CatchText(
                      role,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                      align: TextAlign.center,
                    ),
                  CatchBadge.functional(
                    label: hostProfileStatusLabel(profile.status, l10n),
                    tone: profile.isActive
                        ? CatchBadgeTone.success
                        : CatchBadgeTone.neutral,
                  ),
                ],
              ),
              if (bio != null && bio.isNotEmpty) CatchText(bio),
              // Hidden until they host for someone.
              if (hosted case final hosted?)
                CatchSection(
                  title:
                      l10n.hostsHostOrganizerTeamScreenTitleOrganizersYouHost,
                  children: [
                    for (final organizer in hosted)
                      CatchIndexRow(
                        key: ValueKey<String>(
                          'profile-preview-${organizer.id}',
                        ),
                        title: organizer.name,
                        end: CatchRowEnd.value(
                          organizer.isOwnedBy(profile.uid)
                              ? l10n.hostOrganizerTeamRoleOwner
                              : l10n.hostOrganizerTeamRoleHost,
                        ),
                        onTap: null,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The label for a host profile status.
String hostProfileStatusLabel(
  HostProfileStatus status,
  AppLocalizations l10n,
) => switch (status) {
  HostProfileStatus.active => l10n.hostsProfileStatusActive,
  HostProfileStatus.pending => l10n.hostsProfileStatusPending,
  HostProfileStatus.suspended => l10n.hostsProfileStatusSuspended,
};
