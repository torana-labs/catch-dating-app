import 'package:catch_dating_app/contexts/events/data/event_callable_responses.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_activity_visuals.dart';
import 'package:catch_dating_app/contexts/events/parts/event_backdrop_image.dart';
import 'package:catch_dating_app/pages/event/attendee_event_share_controller.dart';
import 'package:catch_dating_app/pages/event/event_invite_share_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showEventShareCardSheet(
  BuildContext context, {
  required Event event,
  required ExternalShareController share,
  String? inviteCode,
  String? inviteLinkId,
  Uri? inviteUri,
  Future<void> Function()? onShareIntent,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => CatchExternalShareSheet(
      media: EventShareCard(event: event),
      share: share,
      fileName: 'catch-event-invite.png',
      buttonLabel: context.l10n.eventsInviteShareButton,
      footnote: context.l10n.eventsInviteShareFootnote,
      subject: EventInviteShareCopy.subject(event, context.l10n),
      text: EventInviteShareCopy.eventDetailInviteText(
        event,
        l10n: context.l10n,
        inviteCode: inviteCode,
        inviteLinkId: inviteLinkId,
        inviteUri: inviteUri,
      ),
      onShareIntent: onShareIntent,
    ),
  );
}

/// Creates the attendee's stable referral link before opening the native share
/// sheet. If audience projection is still converging, sharing still works with
/// the ordinary event URL and never makes a false attribution claim.
Future<void> showTrackedAttendeeEventShareCardSheet(
  BuildContext context, {
  required Event event,
  required ExternalShareController share,
  required AttendeeEventShareActions actions,
  String? fallbackInviteCode,
  String? fallbackInviteLinkId,
}) async {
  CreateEventInviteLinkCallableResponse? personalLink;
  for (var attempt = 0; attempt < 3 && personalLink == null; attempt += 1) {
    try {
      personalLink = await actions.createInviteLink(
        eventId: event.id,
        isExternalEvent: event.eventOrigin?.isExternal == true,
        label: context.l10n.eventsAttendeeShareLinkLabel,
      );
    } on Object {
      if (attempt < 2) {
        await Future<void>.delayed(Duration(milliseconds: 250 * (attempt + 1)));
      }
    }
  }
  if (!context.mounted) return;
  await showEventShareCardSheet(
    context,
    event: event,
    share: share,
    inviteCode: personalLink == null ? fallbackInviteCode : null,
    inviteLinkId: personalLink == null ? fallbackInviteLinkId : null,
    inviteUri: personalLink == null
        ? null
        : AppDeepLinks.eventInvite(personalLink.inviteToken),
    onShareIntent: personalLink == null
        ? null
        : () => actions.recordShareIntent(
            eventId: event.id,
            inviteLinkId: personalLink!.inviteLinkId,
          ),
  );
}

class EventShareCard extends StatelessWidget {
  const EventShareCard({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final visual = eventActivityVisual(event.activityKind, context: context);
    final priceLabel = event.isFree
        ? context.l10n.eventsInviteShareFree
        : EventFormatters.priceInPaise(
            event.priceInPaise,
            currencyCode: event.currency,
          );

    // One ink spotlight: the event artwork inset at the top, the copy below
    // in the spotlight's night ink.
    return AspectRatio(
      aspectRatio: CatchLayout.richShareCardAspectRatio,
      child: CatchSurface(
        block: CatchSurfaceBlock.spotlight,
        color: CatchSurfaceColor.ink,
        padding: CatchSurfacePadding.md,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CatchPosterImage(
                media: EventBackdropImage(
                  visual: visual,
                  dense: true,
                  iconAlignment: Alignment.centerRight,
                  iconSize: CatchLayout.eventHeroBackdropIconSize,
                  iconOpacity: CatchOpacity.fallbackArtworkIcon,
                ),
                mediaOverlay: Padding(
                  padding: CatchInsets.content,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CatchBadge.onDark(
                        label: context.l10n.eventsEventShareCardTextCatchInvite,
                      ),
                      const Spacer(),
                      CatchIconTile(
                        icon: visual.icon,
                        iconColor: visual.accent,
                        backgroundColor: t.primaryInk.withValues(
                          alpha: CatchOpacity.scrimFill,
                        ),
                        borderColor: visual.accent.withValues(
                          alpha: CatchOpacity.subtleBorder,
                        ),
                        size: CatchLayout.richShareCardHeaderIconExtent,
                        iconSize: CatchIconSize.md,
                        radius: CatchRadius.pill,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            gapH16,
            CatchText(
              event.activitySummaryLabel,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
              maxLines: 1,
            ),
            gapH4,
            CatchText(
              event.title,
              variant: CatchTextVariant.displaySection,
              maxLines: 2,
            ),
            gapH12,
            CatchMetaRow(
              icon: CatchIcons.date,
              label: event.longDateLabel,
              color: visual.accent,
            ),
            gapH6,
            CatchMetaRow(
              icon: CatchIcons.time,
              label: event.timeRangeLabel,
              color: visual.accent,
            ),
            gapH6,
            CatchMetaRow(
              icon: CatchIcons.location,
              label: event.locationName,
              color: visual.accent,
            ),
            gapH12,
            Wrap(
              spacing: CatchSpacing.micro6,
              runSpacing: CatchSpacing.micro6,
              children: [
                EventShareChip(label: priceLabel),
                EventShareChip(label: _spotsLabel(event, context.l10n)),
              ],
            ),
            gapH12,
            CatchAttributionRow(
              brandLabel: context.l10n.coreCatchShareCardFooterTextCatch,
              trailing: context.l10n.eventsInviteShareFooter,
            ),
          ],
        ),
      ),
    );
  }
}

class EventShareChip extends StatelessWidget {
  const EventShareChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) =>
      CatchBadge(label: label, tone: CatchBadgeTone.brand);
}

String _spotsLabel(Event event, AppLocalizations l10n) {
  final spots = event.spotsRemaining;
  if (spots == 0) return l10n.eventsInviteShareWaitlistOpen;
  return l10n.eventsInviteShareSpotsLeft(count: spots);
}
