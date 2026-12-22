import 'dart:async';

import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_draft.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens a host's profile.
typedef OrganizerHostProfileHandler = void Function(String hostUid);

/// Starts a conversation with a host.
typedef OrganizerHostMessageHandler =
    Future<void> Function(BuildContext context, OrganizerHostProfile host);

/// What people say: the latest reviews, a row each with the organizer's
/// answer. The average is in the heading, so it is not said again here.
class OrganizerRatingSection extends StatelessWidget {
  const OrganizerRatingSection({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: context.l10n.eventPageReviewsTitle,
      children: [
        for (final review in page.latestReviews.take(3))
          CatchIndexRow(
            title: review.reviewerName,
            badge: const CatchIndexRowBadge(
              label: 'Booked on Outmore',
              tone: CatchBadgeTone.success,
            ),
            body: review.comment,
            meta:
                '${EventFormatters.shortMonth(review.createdAt)} ${review.createdAt.year}',
            footer: switch (review.reply) {
              final reply? => CatchText(
                '${reply.hostName} replied: ${reply.message}',
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              null => null,
            },
            trailing: CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g4,
              align: CatchStackAlign.center,
              children: [
                CatchIcon(CatchIcons.rating, size: CatchIconSize.xs),
                CatchText('${review.rating}', numeric: true),
              ],
            ),
            density: CatchIndexRowSize.roomy,
            onTap: null,
          ),
      ],
    );
  }
}

/// A page review as the shared review card takes it. The record never names
/// the reviewer's account or the host's, so neither can this.
Review organizerPageReviewCard(PageReview review, String organizerId) => Review(
  id: review.id ?? '',
  organizerId: organizerId,
  reviewerName: review.reviewerName,
  rating: review.rating,
  comment: review.comment,
  createdAt: review.createdAt,
  ownerResponse: switch (review.reply) {
    final reply? => ReviewOwnerResponse(
      hostUserId: '',
      hostName: reply.hostName,
      hostAvatarUrl: reply.hostAvatarUrl,
      message: reply.message,
      createdAt: reply.updatedAt,
      updatedAt: reply.updatedAt,
    ),
    null => null,
  },
);

/// "5 stars", the bar and the count for one star rating.
class OrganizerStarsRow extends StatelessWidget {
  const OrganizerStarsRow({
    super.key,
    required this.stars,
    required this.count,
    required this.total,
  });

  final int stars;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        CatchText(
          context.l10n.organizerPageStars(stars: stars),
          variant: CatchTextVariant.bodyMeta,
          numeric: true,
        ),
        Expanded(
          child: CatchMeter(
            value: count,
            max: total,
            size: CatchMeterSize.sm,
            label: context.l10n.organizerPageStarsRow(
              stars: stars,
              count: count,
            ),
          ),
        ),
        CatchText(
          '$count',
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          numeric: true,
        ),
      ],
    );
  }
}

/// About: the organiser in their own words, their formats as tags, and who
/// runs it, each host a row that opens their profile, with Message where the
/// guest may write to them.
class OrganizerAboutSection extends StatelessWidget {
  const OrganizerAboutSection({
    super.key,
    required this.page,
    required this.hosts,
    required this.messageableHostUids,
    this.isMessageHostPending = false,
    this.onViewHostProfile,
    this.onMessageHost,
  });

  final OrganizerPage page;
  final List<OrganizerHostProfile> hosts;
  final Set<String> messageableHostUids;
  final bool isMessageHostPending;
  final OrganizerHostProfileHandler? onViewHostProfile;
  final OrganizerHostMessageHandler? onMessageHost;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tags = page.formats;
    final facts = OrganizerPageDraft.of(context)?.facts ?? const [];
    final viewProfile = onViewHostProfile;
    final message = onMessageHost;
    return CatchSection(
      title: l10n.organizerPageAbout,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchText(page.description),
            if (tags.isNotEmpty || facts.isNotEmpty || hosts.isNotEmpty)
              CatchSection(
                children: [
                  if (tags.isNotEmpty)
                    CatchIndexRow(
                      title: 'What they do',
                      body: tags.join(', '),
                      density: CatchIndexRowSize.regular,
                      onTap: null,
                    ),
                  for (final fact in facts)
                    CatchIndexRow(
                      title: fact.label,
                      body: fact.value,
                      density: CatchIndexRowSize.regular,
                      onTap: null,
                    ),
                  for (final host in hosts)
                    CatchIndexRow(
                      key: ValueKey<String>('organizer-host-${host.uid}'),
                      title: host.displayName,
                      subtitle: switch (host.role) {
                        OrganizerHostRole.owner => 'Runs it',
                        OrganizerHostRole.host => l10n.organizerPageHostHost,
                      },
                      density: CatchIndexRowSize.compact,
                      leading: CatchAvatar.system(
                        size: CatchAvatarSize.md,
                        name: host.displayName,
                        imageUrl: host.avatarUrl,
                      ),
                      action:
                          message == null ||
                              !messageableHostUids.contains(host.uid)
                          ? null
                          : CatchIndexRowAction(
                              label: l10n.organizerPageMessageHost,
                              onPressed: isMessageHostPending
                                  ? null
                                  : () => unawaited(message(context, host)),
                            ),
                      onTap: viewProfile == null
                          ? null
                          : () => viewProfile(host.uid),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
