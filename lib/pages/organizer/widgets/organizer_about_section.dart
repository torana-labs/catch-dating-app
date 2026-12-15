import 'dart:async';

import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_dating_app/pages/reviews/reviews_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens a host's profile.
typedef OrganizerHostProfileHandler = void Function(String hostUid);

/// Starts a conversation with a host.
typedef OrganizerHostMessageHandler =
    Future<void> Function(BuildContext context, OrganizerHostProfile host);

/// Reviews, as the board lays them out: the average in display figures
/// with the count, a bar for each star, the line on who can review, then
/// the latest reviews from the shared reviews list.
class OrganizerRatingSection extends StatelessWidget {
  const OrganizerRatingSection({
    super.key,
    required this.organizer,
    required this.reviews,
    required this.currentUid,
  });

  final Organizer organizer;
  final List<Review> reviews;
  final String? currentUid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rated = organizer.rating > 0 && organizer.reviewCount > 0;
    final counts = {
      for (var stars = 5; stars >= 1; stars--)
        stars: reviews
            .where((review) => review.rating.clamp(1, 5) == stars)
            .length,
    };
    return CatchSection(
      title: l10n.organizerPageReviews,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            if (rated)
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g16,
                align: CatchStackAlign.center,
                children: [
                  CatchText(
                    organizer.rating.toStringAsFixed(1),
                    variant: CatchTextVariant.displayXl,
                    numeric: true,
                  ),
                  Flexible(
                    child: CatchText(
                      l10n.organizerPageReviewCount(
                        count: organizer.reviewCount,
                      ),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ),
                ],
              ),
            if (reviews.isNotEmpty)
              CatchStack(
                gap: CatchStackGap.g6,
                children: [
                  for (final MapEntry(key: stars, value: count)
                      in counts.entries)
                    OrganizerStarsRow(
                      stars: stars,
                      count: count,
                      total: reviews.length,
                    ),
                ],
              ),
            CatchText(
              l10n.organizerPageReviewsNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            OrganizerReviewsSection(reviews: reviews, currentUid: currentUid),
          ],
        ),
      ],
    );
  }
}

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
/// guest may write to them. Nothing when none of that is known.
class OrganizerAboutSection extends StatelessWidget {
  const OrganizerAboutSection({
    super.key,
    required this.organizer,
    required this.messageableHostUids,
    this.isMessageHostPending = false,
    this.onViewHostProfile,
    this.onMessageHost,
  });

  final Organizer organizer;
  final Set<String> messageableHostUids;
  final bool isMessageHostPending;
  final OrganizerHostProfileHandler? onViewHostProfile;
  final OrganizerHostMessageHandler? onMessageHost;

  /// What they run, as the website's format tags: each activity, then the
  /// organiser's own tags that do not repeat one.
  static List<String> formatsOf(Organizer organizer) {
    final activities = [
      for (final activity
          in organizer.hostDefaults.effectiveSupportedActivityKinds)
        activity.label,
    ];
    final seen = {for (final label in activities) label.toLowerCase()};
    return [
      ...activities,
      for (final tag in visibleOrganizerTags(organizer, limit: 6))
        if (seen.add(tag.toLowerCase())) tag,
    ];
  }

  /// Whether the section has anything to show.
  static bool hasContent(Organizer organizer) =>
      organizer.description.trim().isNotEmpty ||
      formatsOf(organizer).isNotEmpty ||
      organizer.displayHostProfiles.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = organizer.description.trim();
    final tags = formatsOf(organizer);
    final hosts = organizer.displayHostProfiles;
    final viewProfile = onViewHostProfile;
    final message = onMessageHost;
    return CatchSection(
      title: l10n.organizerPageAbout,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            if (text.isNotEmpty) CatchText(text),
            if (tags.isNotEmpty)
              OrganizerTagList(
                tags: tags,
                tone: CatchBadgeTone.neutral,
                size: CatchBadgeSize.md,
              ),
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
