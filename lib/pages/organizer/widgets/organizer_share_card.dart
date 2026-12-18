import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class OrganizerShareCard extends StatelessWidget {
  const OrganizerShareCard({super.key, required this.organizer});

  final Organizer organizer;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final tags = visibleOrganizerTags(
      organizer,
      limit: CatchLayout.richShareCardMaxTags,
    );

    return AspectRatio(
      aspectRatio: CatchLayout.richShareCardAspectRatio,
      child: CatchSurface(
        block: CatchSurfaceBlock.floating,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: OrganizerShareCover(organizer: organizer)),
            gapH14,
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CatchKickerText(
                    label: context
                        .l10n
                        .organizersOrganizerShareCardTextOrganizerOnCatch,
                    color: t.primary,
                  ),
                  gapH6,
                  CatchText(
                    organizer.name,
                    variant: CatchTextVariant.displaySm,
                    maxLines: 2,
                  ),
                  gapH8,
                  CatchMetaRow(
                    icon: CatchIcons.location,
                    label: context.l10n
                        .organizersOrganizerShareCardLabelAreaCitylabel(
                          area: organizer.area,
                          cityLabel: cityLabel(organizer.location),
                        ),
                  ),
                  gapH8,
                  CatchMetaRow(
                    icon: CatchIcons.people,
                    label: organizerMemberCountLabel(organizer),
                  ),
                  if (tags.isNotEmpty) ...[
                    gapH10,
                    OrganizerTagList(tags: tags),
                  ],
                  const Spacer(),
                  CatchAttributionRow(
                    brandLabel: context.l10n.coreCatchShareCardFooterTextCatch,
                    trailing: context.l10n.organizersOrganizerShareCardHostedBy(
                      hostName: organizer.displayHostName,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrganizerShareCover extends StatelessWidget {
  const OrganizerShareCover({super.key, required this.organizer});

  final Organizer organizer;

  @override
  Widget build(BuildContext context) => CatchNetworkImage(
    organizer.primaryOrganizerPhotoUrl ?? '',
    corner: CatchNetworkImageSize.md,
    placeholder: organizerPageCoverColor(organizer),
    semanticLabel: context.l10n
        .organizersOrganizerShareCardSemanticlabelNameCoverPhoto(
          name: organizer.name,
        ),
  );
}
