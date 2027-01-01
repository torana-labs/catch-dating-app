import 'dart:async';

import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens a host's profile.
typedef OrganizerHostProfileHandler = void Function(String hostUid);

/// Starts a conversation with a host.
/// The host [hostUid] could not be written to; [message] says why.
typedef OrganizerMessageFailure = ({String hostUid, String message});

typedef OrganizerHostMessageHandler =
    Future<void> Function(BuildContext context, OrganizerHostProfile host);

/// What people say: the latest reviews in the event page's rows, and what
/// Unverified means when one is. The average is in the heading, so it is not
/// said again here.
class OrganizerReviewsSection extends StatelessWidget {
  const OrganizerReviewsSection({super.key, required this.page});

  final OrganizerPage page;

  /// The most reviews the page shows.
  static const int reviewLimit = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reviews = page.latestReviews.take(reviewLimit).toList();
    return CatchStack(
      children: [
        EventPageReviewsSection(
          reviews: [
            for (final review in reviews) eventPageReviewFrom(review, l10n),
          ],
          onRespond: null,
        ),
        if (reviews.any((review) => !review.verified))
          CatchText(
            l10n.organizerPageUnverifiedNote(brand: Brand.name),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}

/// About: their own words in a box of their own, then a row for each fact and
/// who runs it. A host's row
/// opens their profile, with Message where the guest may write to them.
class OrganizerAboutSection extends StatelessWidget {
  const OrganizerAboutSection({
    super.key,
    required this.page,
    required this.hosts,
    required this.messageableHostUids,
    this.isMessageHostPending = false,
    this.onViewHostProfile,
    this.onMessageHost,
    this.messageFailure,
  });

  final OrganizerPage page;
  final List<OrganizerHostProfile> hosts;
  final Set<String> messageableHostUids;
  final bool isMessageHostPending;
  final OrganizerHostProfileHandler? onViewHostProfile;
  final OrganizerHostMessageHandler? onMessageHost;
  final OrganizerMessageFailure? messageFailure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final facts = organizerPageFacts(page, l10n);
    final viewProfile = onViewHostProfile;
    final message = onMessageHost;
    final described = page.description.isNotEmpty;
    final rows = CatchSection(
      title: described ? null : l10n.organizerPageAbout,
      children: [
        for (final fact in facts)
          CatchIndexRow(
            title: fact.label,
            body: fact.value,
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
        for (final host in hosts) ...[
          if (messageFailure case (
            :final hostUid,
            :final message,
          ) when hostUid == host.uid)
            CatchNotice.inline(body: message, tone: CatchNoticeTone.danger),
          CatchIndexRow(
            key: ValueKey<String>('organizer-host-${host.uid}'),
            title: host.displayName,
            subtitle: switch (host.role) {
              OrganizerHostRole.owner => l10n.organizerPageRunsIt,
              OrganizerHostRole.host => l10n.organizerPageHostHost,
            },
            density: CatchIndexRowSize.compact,
            leading: CatchAvatar.system(
              size: CatchAvatarSize.md,
              name: host.displayName,
              imageUrl: host.avatarUrl,
            ),
            end: message != null && messageableHostUids.contains(host.uid)
                ? CatchRowEnd.action(
                    label: l10n.organizerPageMessageHost,
                    onPressed: isMessageHostPending
                        ? null
                        : () => unawaited(message(context, host)),
                  )
                : viewProfile == null
                ? const CatchRowEnd.none()
                : const CatchRowEnd.opens(),
            onTap: viewProfile == null ? null : () => viewProfile(host.uid),
          ),
        ],
      ],
    );
    if (!described) return rows;
    return CatchStack(
      children: [
        CatchSection(
          title: l10n.organizerPageAbout,
          children: [CatchText(page.description)],
        ),
        if (facts.isNotEmpty || hosts.isNotEmpty) rows,
      ],
    );
  }
}

/// The end of a page built from public pages: whoever runs it can ask for it,
/// and anyone can ask for a correction or its removal.
class OrganizerClaimSection extends StatelessWidget {
  const OrganizerClaimSection({
    super.key,
    required this.page,
    required this.onClaim,
    required this.onReport,
  });

  final OrganizerPage page;

  /// Starts the claim on the website; only a page that can be claimed now
  /// offers it.
  final VoidCallback? onClaim;

  /// Opens the form to correct or take down the page.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.organizerPageClaimTitle,
      children: [
        if (page.claimPath != null)
          CatchIndexRow(
            title: l10n.organizerPageClaim,
            end: const CatchRowEnd.opens(),
            onTap: onClaim,
          ),
        CatchIndexRow(
          title: l10n.organizerPageReport,
          end: const CatchRowEnd.opens(),
          onTap: onReport,
        ),
      ],
    );
  }
}
