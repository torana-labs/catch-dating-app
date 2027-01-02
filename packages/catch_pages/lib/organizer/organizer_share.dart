import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_pages/organizer/widgets/organizer_share_card.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showOrganizerShareCardSheet(
  BuildContext context, {
  required OrganizerPage page,
  String? hostName,
  required ExternalShareController share,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => CatchExternalShareSheet(
      media: OrganizerShareCard(page: page, hostName: hostName),
      share: share,
      fileName: 'outmore-organizer-card.png',
      buttonLabel:
          context.l10n.organizersOrganizerHeroAppBarTooltipShareOrganizer,
      footnote: context.l10n.organizersOrganizerShareCardFootnote,
      subject: page.name,
      text: organizerShareText(page, context.l10n),
    ),
  );
}

String organizerShareText(OrganizerPage page, AppLocalizations l10n) {
  final uri = AppDeepLinks.organizer(page.organizerId, publicPath: page.path);
  return [
    l10n.organizersOrganizerShareTextIntro(organizerName: page.name),
    organizerPageCityLine(page),
    uri.toString(),
  ].join('\n');
}
