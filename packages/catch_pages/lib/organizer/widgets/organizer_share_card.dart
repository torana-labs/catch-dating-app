import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class OrganizerShareCard extends StatelessWidget {
  const OrganizerShareCard({super.key, required this.page, this.hostName});

  final OrganizerPage page;

  /// The person who runs it, when the reader may know.
  final String? hostName;

  @override
  Widget build(BuildContext context) {
    final tags = page.formats.take(CatchLayout.richShareCardMaxTags).toList();

    return AspectRatio(
      aspectRatio: CatchLayout.richShareCardAspectRatio,
      child: CatchSurface(
        block: CatchSurfaceBlock.floating,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: OrganizerShareCover(page: page)),
            gapH14,
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CatchText(
                    context
                        .l10n
                        .organizersOrganizerShareCardTextOrganizerOnCatch,
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.primary,
                  ),
                  gapH6,
                  CatchText(
                    page.name,
                    variant: CatchTextVariant.displaySm,
                    maxLines: 2,
                  ),
                  gapH8,
                  CatchMetaRow(
                    icon: CatchIcons.location,
                    label: organizerPageCityLine(page),
                  ),
                  if (page.followerCount > 0) ...[
                    gapH8,
                    CatchMetaRow(
                      icon: CatchIcons.people,
                      label: context.l10n.organizerPageFollowers(
                        count: page.followerCount,
                      ),
                    ),
                  ],
                  if (tags.isNotEmpty) ...[
                    gapH10,
                    OrganizerTagList(tags: tags),
                  ],
                  const Spacer(),
                  CatchAttributionRow(
                    brandLabel: context.l10n.coreCatchShareCardFooterTextCatch,
                    trailing: context.l10n.organizersOrganizerShareCardHostedBy(
                      hostName: hostName ?? page.name,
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
  const OrganizerShareCover({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) => CatchNetworkImage(
    page.coverUrl ?? '',
    corner: CatchNetworkImageSize.md,
    placeholder: organizerPageCoverColor(page),
    semanticLabel: context.l10n
        .organizersOrganizerShareCardSemanticlabelNameCoverPhoto(
          name: page.name,
        ),
  );
}
