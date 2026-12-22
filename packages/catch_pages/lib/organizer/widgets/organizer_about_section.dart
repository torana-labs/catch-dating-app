import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_pages/reviews/reviews_section.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens a host's profile.
typedef OrganizerHostProfileHandler = void Function(String hostUid);

/// Starts a conversation with a host.
typedef OrganizerHostMessageHandler =
    Future<void> Function(BuildContext context, OrganizerHostProfile host);

/// Reviews, as the board lays them out: the average in display figures
/// with the count, a bar for each star, the line on who can review, then
/// the latest reviews.
class OrganizerRatingSection extends StatelessWidget {
  const OrganizerRatingSection({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final summary = page.reviewSummary;
    return CatchSection(
      title: l10n.organizerPageReviews,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            if (summary.rating case final rating?)
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g16,
                align: CatchStackAlign.center,
                children: [
                  CatchText(
                    rating.toStringAsFixed(1),
                    variant: CatchTextVariant.displayXl,
                    numeric: true,
                  ),
                  Flexible(
                    child: CatchText(
                      l10n.organizerPageReviewCount(
                        count: summary.verifiedCount,
                      ),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ),
                ],
              ),
            if (summary.count > 0)
              CatchStack(
                gap: CatchStackGap.g6,
                children: [
                  for (final MapEntry(key: stars, value: count)
                      in summary.byStars.entries)
                    OrganizerStarsRow(
                      stars: stars,
                      count: count,
                      total: summary.count,
                    ),
                ],
              ),
            CatchText(
              l10n.organizerPageReviewsNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            OrganizerReviewsSection(
              reviews: [
                for (final review in page.latestReviews)
                  organizerPageReviewCard(review, page.organizerId),
              ],
              currentUid: null,
            ),
          ],
        ),
      ],
    );
  }
}

/// A page review as the shared review card takes it. The record never names
/// the reviewer's account or the host's, so neither can this.
Review organizerPageReviewCard(
  OrganizerPageReview review,
  String organizerId,
) => Review(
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
            if (tags.isNotEmpty)
              OrganizerTagList(tags: tags, tone: CatchBadgeTone.neutral),
            if (hosts.isNotEmpty)
              CatchSection(
                kicker: l10n.organizerPageWhoRunsIt,
                children: [
                  for (final host in hosts)
                    CatchIndexRow(
                      key: ValueKey<String>('organizer-host-${host.uid}'),
                      title: host.displayName,
                      subtitle: switch (host.role) {
                        OrganizerHostRole.owner => l10n.organizerPageHostOwner,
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
