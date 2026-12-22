import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/organizer/widgets/organizer_share_card.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showOrganizerShareCardSheet(
  BuildContext context, {
  required Organizer organizer,
  required ExternalShareController share,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => CatchExternalShareSheet(
      media: OrganizerShareCard(organizer: organizer),
      share: share,
      fileName: 'catch-organizer-card.png',
      buttonLabel:
          context.l10n.organizersOrganizerHeroAppBarTooltipShareOrganizer,
      footnote: context.l10n.organizersOrganizerShareCardFootnote,
      subject: organizer.name,
      text: organizerShareText(organizer, context.l10n),
    ),
  );
}

String organizerShareText(Organizer organizer, AppLocalizations l10n) {
  final uri = AppDeepLinks.organizer(
    organizer.id,
    publicPath: organizer.publicPage?.canonicalPath,
  );
  return [
    l10n.organizersOrganizerShareTextIntro(organizerName: organizer.name),
    '${organizer.area}, ${cityLabel(organizer.location)}',
    uri.toString(),
  ].join('\n');
}
