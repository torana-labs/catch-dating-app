import 'package:catch_events/parts/event_draft_poster.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_preview.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// After publishing, in board order: the Published badge, the headline and
/// the two-day sentence, the poster, the link with Copy link, the door QR,
/// and the two share buttons.
class CreateShareBody extends StatelessWidget {
  const CreateShareBody({
    super.key,
    required this.state,
    required this.link,
    required this.onCopyLink,
    required this.onPrint,
    required this.onShareStory,
    required this.onShareWhatsApp,
    this.shareError,
  });

  final CreateFlowState state;

  /// The event's public link, as shown.
  final String link;
  final VoidCallback onCopyLink;
  final VoidCallback onPrint;
  final VoidCallback onShareStory;
  final VoidCallback onShareWhatsApp;

  /// Why the link was not copied or shared.
  final Object? shareError;

  @override
  Widget build(BuildContext context) {
    final preview = CreatePreview.of(context, state);
    final l10n = context.l10n;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchStack(
          align: CatchStackAlign.start,
          children: [
            CatchBadge(
              label: l10n.hostCreatePublished,
              tone: CatchBadgeTone.success,
              icon: CatchIcons.success,
            ),
            CatchText(
              l10n.hostCreateStepTitle(step: CreateStep.share.name),
              variant: CatchTextVariant.pageTitle,
            ),
            CatchText(l10n.hostCreateShareNote, tone: CatchTextTone.secondary),
          ],
        ),
        EventDraftPoster(
          draft: state.draft,
          untitled: l10n.hostCreateUntitled,
          formatLabel: preview.formatLabel,
          when: preview.when,
          place: preview.place,
          counts: preview.counts,
        ),
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostEventsShareLinkTitle,
              value: link,
              action: CatchRowEndAction(
                key: const ValueKey<String>('create-copy-link'),
                label: l10n.hostCreateCopyLink,
                onPressed: onCopyLink,
              ),
            ),
            CatchLinkRow(
              title: l10n.hostCreateQrTitle,
              support: l10n.hostCreateQrNote,
              onTap: onPrint,
            ),
          ],
        ),
        CatchStack(
          children: [
            if (shareError case final error?) CatchLocalizedErrorBanner(error),
            CatchButton(
              key: const ValueKey<String>('create-share-story'),
              label: l10n.hostCreateShareStory,
              leading: CatchIcon(CatchIcons.share),
              fullWidth: true,
              onPressed: onShareStory,
            ),
            CatchButton(
              key: const ValueKey<String>('create-share-whatsapp'),
              label: l10n.hostCreateTellFollowers,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onShareWhatsApp,
            ),
          ],
        ),
      ],
    );
  }
}
