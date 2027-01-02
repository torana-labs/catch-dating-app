import 'dart:async';

import 'package:catch_host_app/insights/host_reviews_body.dart';
import 'package:catch_host_app/insights/host_reviews_controller.dart';
import 'package:catch_host_app/insights/host_reviews_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Every review of the organizer, opened from Insights, on the ones to
/// answer. Replying needs the page permission, as the server checks.
class HostReviewsScreen extends ConsumerStatefulWidget {
  const HostReviewsScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<HostReviewsScreen> createState() => _HostReviewsScreenState();
}

class _HostReviewsScreenState extends ConsumerState<HostReviewsScreen> {
  HostReviewsFilter _filter = HostReviewsFilter.toAnswer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final Widget body;
    if (read.gap == HostOrganizerScopeGap.loading) {
      body = HostReviewsBody(
        state: const HostReviewsState(status: HostReviewsStatus.loading),
        filter: _filter,
        onFilter: (_) {},
        onReview: null,
        onRetry: () {},
      );
    } else if (scope == null || organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      final organizerId = organizer.id;
      final canReply = ref
          .watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          )
          .has(OrganizerPermission.page);
      body = HostReviewsBody(
        state: ref.watch(hostReviewsControllerProvider(organizerId)),
        filter: _filter,
        onFilter: (filter) => setState(() => _filter = filter),
        onReview: canReply
            ? (review) => unawaited(openReviewReply(context, review))
            : null,
        onRetry: () =>
            ref.invalidate(watchReviewsForOrganizerProvider(organizerId)),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-reviews-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          kicker: l10n.hostTodayInsights,
          title: l10n.hostReviewsTitle,
        ),
        body: body,
      ),
    );
  }
}
