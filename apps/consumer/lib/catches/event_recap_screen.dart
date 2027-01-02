import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_connections/data/swipe_candidate_repository.dart';
import 'package:catch_consumer_app/catches/event_recap_controller.dart';
import 'package:catch_consumer_app/catches/event_recap_screen_state.dart';
import 'package:catch_consumer_app/catches/event_recap_view_model.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_organizers/actions/organizer_follow_controller.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/photos/event_photos_live_section.dart';
import 'package:catch_pages/reviews/review_star_copy.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// After the event (RbAppAfter, RbAppDinnerAfter): how it went, the group
/// chat, the photos, the people you'd like to see again and the
/// organiser's next event.
class EventRecapScreen extends ConsumerStatefulWidget {
  const EventRecapScreen({super.key, required this.eventId, this.now});

  final String eventId;

  /// Fixes the clock for captures and tests.
  final DateTime? now;

  @override
  ConsumerState<EventRecapScreen> createState() => _EventRecapScreenState();
}

class _EventRecapScreenState extends ConsumerState<EventRecapScreen> {
  final Set<String> _picked = <String>{};
  final Set<String> _pending = <String>{};
  EventRecapPickFailure? _pickFailure;
  int? _pendingRating;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;
    final viewModelState = catchAsyncStateFromAsyncValue(
      ref.watch(eventRecapViewModelProvider(eventId)),
    );
    final viewModel = viewModelState.value;
    final event = viewModel?.event;
    final user = catchAsyncStateFromAsyncValue(
      ref.watch(watchUserProfileProvider),
    ).value;
    final uid = user?.uid;
    final state = buildEventRecapScreenState(
      eventId: eventId,
      l10n: context.l10n,
      now: _now,
      inputs: EventRecapInputs(
        viewModel: viewModelState,
        rosterProfiles: _watchRosterProfiles(viewModel),
        organizerName: event == null
            ? null
            : _value(
                ref.watch(watchOrganizerProvider(event.organizerId)),
              )?.name,
        currentUser: user,
        participation: uid == null
            ? null
            : _value(ref.watch(watchEventParticipationProvider(eventId, uid))),
        feedback: uid == null
            ? null
            : _value(
                ref.watch(
                  watchUserEventSuccessFeedbackProvider(
                    eventId: eventId,
                    uid: uid,
                  ),
                ),
              ),
        assignment: uid == null
            ? null
            : _value(
                ref.watch(
                  watchUserEventSuccessAssignmentProvider(
                    eventId: eventId,
                    uid: uid,
                  ),
                ),
              ),
        chatAccess: uid == null
            ? null
            : _value(ref.watch(eventChatAccessProvider(eventId))),
        organizerEvents: event == null
            ? const <Event>[]
            : _value(
                    ref.watch(
                      watchActiveEventsForOrganizerProvider(
                        ActiveOrganizerEventsQuery(
                          organizerId: event.organizerId,
                          day: _now,
                        ),
                      ),
                    ),
                  ) ??
                  const <Event>[],
        pickedIds: _picked,
        pendingRating: _pendingRating,
        followedOrganizerIds: _value(
          ref.watch(currentUserFollowedOrganizerIdsProvider),
        ),
      ),
    );

    final followMutation = event == null
        ? null
        : OrganizerFollowController.joinMutation(event.organizerId);
    final follow = followMutation == null ? null : ref.watch(followMutation);
    final rate = ref.watch(EventRecapController.rateMutation);

    final ready = state is EventRecapReady ? state : null;
    final data = switch (state) {
      EventRecapLoading() => const CatchData<EventRecapReady>.loading(),
      EventRecapError(:final error, :final retryIntent) =>
        catchDataFailed<EventRecapReady>(
          context,
          error,
          failed: context.l10n.afterEventFailed,
          errorContext: AppErrorContext.event,
          onRetry: () => _retry(retryIntent),
        ),
      EventRecapMissingEvent() => CatchData<EventRecapReady>.empty(
        CatchEmptyState(
          icon: CatchIcons.noResults,
          title: context.l10n.swipesEventRecapScreenTitleEventNotFound,
          message: context
              .l10n
              .eventSuccessEventSuccessCompanionScreenStateMessageThisEventIsNo,
          actions: [CatchErrorBackButton(onPressed: _close)],
        ),
      ),
      EventRecapReady() => CatchData.ready(state),
    };

    return CatchRoot(
      format: ready?.format,
      child: CatchScreen(
        key: const ValueKey<String>('after-event-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.moment,
          back: CatchTopBarBack(
            label: context.l10n.swipesEventRecapScreenTooltipCloseRecap,
            close: true,
            onPressed: _close,
          ),
        ),
        body: EventRecapReadyBody(
          data: data,
          photos: EventPhotosLiveSection(eventId: eventId, showLoading: false),
          pendingPicks: _pending,
          onRate: event == null || ready == null
              ? null
              : (rating) => _rate(event, ready, rating),
          onOpenChat: () => context.pushNamed(
            Routes.eventChatScreen.name,
            pathParameters: {'eventId': eventId},
          ),
          onFilters: () => context.pushNamed(Routes.filtersScreen.name),
          onPick: _pick,
          onRetryPeople: () =>
              _retryRosterProfiles(ready?.people.attendeeIds ?? const []),
          onFinishProfile: () => context.push(
            profileCompletionLocation(
              from: Routes.eventRecapScreen.path.replaceFirst(
                ':eventId',
                eventId,
              ),
            ),
          ),
          onOpenNext: (next) => context.pushNamed(
            Routes.eventDetailScreen.name,
            pathParameters: {
              'organizerId': next.organizerId,
              'eventId': next.eventId,
            },
            extra: next.event,
          ),
          followPending: follow?.isPending ?? false,
          followError: follow == null ? null : failedMutationError(follow),
          rateError: failedMutationError(rate),
          pickFailure: _pickFailure,
          onFollow: () {
            if (ready != null) _follow(ready.organizerId);
          },
          onOpenOrganizer: () {
            if (ready == null) return;
            context.pushNamed(
              Routes.organizerDetailScreen.name,
              pathParameters: {'organizerId': ready.organizerId},
            );
          },
        ),
      ),
    );
  }

  CatchAsyncState<Map<String, PublicProfile>> _watchRosterProfiles(
    EventRecapViewModel? viewModel,
  ) {
    final attendeeIds = viewModel?.attendeeIds ?? const <String>[];
    if (attendeeIds.isEmpty) {
      return const CatchAsyncState.data(<String, PublicProfile>{});
    }
    // One batched fetch for every row instead of a stream per person.
    return catchAsyncStateFromAsyncValue(
      ref.watch(publicProfilesByIdsProvider(PublicProfilesQuery(attendeeIds))),
    );
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(Routes.dashboardScreen.name);
    }
  }

  void _retry(EventRecapRetryIntent intent) {
    ref.invalidate(watchEventProvider(intent.eventId));
    ref.invalidate(swipeCandidatesProvider(intent.eventId));
    ref.invalidate(uidProvider);
  }

  void _retryRosterProfiles(Iterable<String> attendeeIds) {
    ref.invalidate(
      publicProfilesByIdsProvider(PublicProfilesQuery(attendeeIds)),
    );
  }

  void _pick(String attendeeId) {
    if (_picked.contains(attendeeId) || _pending.contains(attendeeId)) return;
    setState(() {
      _pending.add(attendeeId);
      _pickFailure = null;
    });
    unawaited(
      EventRecapController.pickMutation
          .run(ref, (tx) async {
            await tx
                .get(eventRecapControllerProvider.notifier)
                .pick(eventId: widget.eventId, targetId: attendeeId);
          })
          .then(
            (_) {
              if (!mounted) return;
              setState(() {
                _pending.remove(attendeeId);
                _picked.add(attendeeId);
              });
            },
            onError: (Object error) {
              if (!mounted) return;
              setState(() {
                _pending.remove(attendeeId);
                _pickFailure = (
                  attendeeId: attendeeId,
                  error: writeFailure(error),
                );
              });
            },
          ),
    );
  }

  void _follow(String organizerId) {
    OrganizerFollowController.joinMutation(organizerId).run(ref, (tx) async {
      await tx
          .get(organizerFollowControllerProvider.notifier)
          .join(organizerId);
    }).ignore();
  }

  void _rate(Event event, EventRecapReady state, int rating) {
    setState(() => _pendingRating = rating);
    unawaited(
      EventRecapController.rateMutation
          .run(ref, (tx) async {
            await tx
                .get(eventRecapControllerProvider.notifier)
                .rate(
                  event: event,
                  rating: rating,
                  pickedCount: _picked.length,
                  existing: state.rating.existingFeedback,
                );
          })
          .then(
            (_) {},
            onError: (Object _) {
              if (mounted) setState(() => _pendingRating = null);
            },
          ),
    );
  }
}

T? _value<T extends Object>(AsyncValue<T?> value) =>
    catchAsyncStateFromAsyncValue(value).value;

/// Who could not be picked, and why.
typedef EventRecapPickFailure = ({String attendeeId, Object error});

/// The ready screen, provider-free so captures and tests can pump it.
class EventRecapReadyBody extends StatelessWidget {
  const EventRecapReadyBody({
    super.key,
    required this.data,
    required this.onRate,
    required this.onOpenChat,
    required this.onFilters,
    required this.onPick,
    required this.onRetryPeople,
    required this.onFinishProfile,
    required this.onOpenNext,
    required this.onFollow,
    required this.onOpenOrganizer,
    this.photos,
    this.pendingPicks = const <String>{},
    this.followPending = false,
    this.followError,
    this.rateError,
    this.pickFailure,
  });

  final CatchData<EventRecapReady> data;
  final Set<String> pendingPicks;
  final ValueChanged<int>? onRate;
  final VoidCallback onOpenChat;
  final VoidCallback onFilters;
  final ValueChanged<String> onPick;
  final VoidCallback onRetryPeople;
  final VoidCallback onFinishProfile;
  final ValueChanged<EventRecapNextState> onOpenNext;
  final VoidCallback onFollow;
  final VoidCallback onOpenOrganizer;
  final bool followPending;

  /// Why following the organiser did not go through.
  final Object? followError;

  /// Why the stars were not saved.
  final Object? rateError;
  final EventRecapPickFailure? pickFailure;

  /// The event's photos, for guests who checked in.
  final Widget? photos;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<EventRecapReady>(
      data: data,
      sample: EventRecapReady.sample,
      lane: CatchPageBodySize.reading,
      sectionsBuilder: (state) {
        final rating = state.rating;
        final chat = state.chat;
        final people = state.people;
        final next = state.next;
        final organizerName = state.organizerName;
        final peopleEmpty = people.empty;
        // Null when there are people to pick; their rows follow the note instead.
        final Widget? instead = people.needsProfile
            ? CatchEmptyState(
                key: SwipeKeys.afterEventFinishProfile,
                icon: CatchIcons.person,
                title: l10n.afterEventNeedsProfileTitle,
                message: l10n.afterEventNeedsProfileBody,
                actions: [
                  CatchButton(
                    label: l10n.afterEventNeedsProfileAction,
                    variant: CatchButtonVariant.secondary,
                    onPressed: onFinishProfile,
                  ),
                ],
              )
            : peopleEmpty != null
            ? CatchEmptyState(
                icon: peopleEmpty.icon,
                title: peopleEmpty.title,
                message: peopleEmpty.message,
              )
            : switch (people.status) {
                EventRecapProfileLookupStatus.loading => CatchSkeleton.content(
                  child: Column(
                    children: [
                      for (var index = 0; index < 3; index += 1)
                        const CatchPersonRow(
                          name: CatchSkeleton.samplePersonName,
                          support: CatchSkeleton.sampleDateText,
                        ),
                    ],
                  ),
                ),
                EventRecapProfileLookupStatus.error =>
                  CatchLocalizedErrorBanner(
                    people.error!,
                    title: l10n.afterEventPeopleFailed,
                    context: AppErrorContext.profile,
                    onRetry: onRetryPeople,
                  ),
                EventRecapProfileLookupStatus.ready => null,
              };
        // How picking works helps only where there is someone to pick.
        final explains = !people.needsProfile && peopleEmpty == null;
        return [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchSpacing.s1,
            children: [
              CatchText(
                state.kicker,
                variant: CatchTextVariant.labelKicker,
                tone: CatchTextTone.secondary,
              ),
              CatchText(
                l10n.afterEventTitle,
                variant: CatchTextVariant.pageTitle,
              ),
            ],
          ),
          CatchStack(
            children: [
              if (rateError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  title: l10n.afterEventRatingFailed,
                  context: AppErrorContext.event,
                ),
              Semantics(
                label: l10n.afterEventRatingLabel,
                child: CatchRating.input(
                  value: rating.rating,
                  enabled: rating.enabled && onRate != null,
                  onChanged: (value) => onRate?.call(value),
                  optionLabelBuilder: (stars) =>
                      reviewStarOptionLabel(l10n, stars),
                  optionHintBuilder: (stars) =>
                      reviewStarOptionHint(l10n, stars),
                  optionKeyBuilder: SwipeKeys.afterEventRatingStar,
                  alignment: MainAxisAlignment.start,
                ),
              ),
              CatchText(
                rating.note,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          if (chat != null)
            CatchSection(
              children: [
                CatchLinkRow(
                  key: SwipeKeys.afterEventGroupChat,
                  icon: CatchIcons.chat,
                  title: l10n.afterEventChatTitle,
                  support: chat.subtitle,
                  onTap: onOpenChat,
                ),
              ],
            ),
          ?photos,
          CatchSection(
            title: l10n.afterEventStayInTouchTitle,
            action: !explains && !(peopleEmpty?.filtered ?? false)
                ? null
                : CatchSectionAction(
                    label: l10n.afterEventFilters,
                    onPressed: onFilters,
                  ),
            children: [
              if (explains)
                CatchStack(
                  children: [
                    CatchText(
                      l10n.afterEventStayInTouchBody,
                      tone: CatchTextTone.secondary,
                    ),
                    CatchText(
                      [?people.countNote, people.windowNote].join(' · '),
                      variant: CatchTextVariant.labelKicker,
                      tone: CatchTextTone.secondary,
                    ),
                  ],
                ),
              ?instead,
              if (instead == null)
                for (final row in people.rows) ...[
                  if (pickFailure case (
                    :final attendeeId,
                    :final error,
                  ) when attendeeId == row.attendeeId)
                    CatchLocalizedErrorBanner(
                      error,
                      title: l10n.afterEventPickFailed,
                      context: AppErrorContext.swipes,
                    ),
                  CatchPersonRow(
                    key: SwipeKeys.afterEventPerson(row.attendeeId),
                    name: row.name,
                    imageUrl: row.photoUrl,
                    support: [row.subtitle, ?row.body].join('\n'),
                    action: CatchRowEndAction(
                      label: row.picked
                          ? l10n.afterEventPicked
                          : l10n.afterEventPick,
                      onPressed:
                          row.picked ||
                              !people.canPick ||
                              pendingPicks.contains(row.attendeeId)
                          ? null
                          : () => onPick(row.attendeeId),
                    ),
                  ),
                ],
              if (people.othersNote case final note?)
                CatchText(
                  note,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
          if (next != null)
            CatchSurface(
              key: SwipeKeys.afterEventNext,
              block: CatchSurfaceBlock.spotlight,
              color: _surfaceColor(state.format),
              child: CatchStack(
                children: [
                  CatchText(next.kicker, variant: CatchTextVariant.labelKicker),
                  CatchText(
                    next.title,
                    variant: CatchTextVariant.displaySection,
                  ),
                  CatchButton(
                    label: l10n.afterEventBookNext,
                    onPressed: () => onOpenNext(next),
                    fullWidth: true,
                  ),
                ],
              ),
            ),
          if (organizerName != null && state.following == false)
            CatchStack(
              children: [
                if (followError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    title: l10n.afterEventFollowFailed,
                    context: AppErrorContext.organizer,
                  ),
                CatchButton(
                  key: SwipeKeys.afterEventFollowOrganizer,
                  label: l10n.afterEventFollowOrganizer(
                    organizer: organizerName,
                  ),
                  variant: CatchButtonVariant.secondary,
                  status: followPending
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: onFollow,
                  fullWidth: true,
                ),
              ],
            )
          else if (next == null)
            CatchButton(
              key: SwipeKeys.afterEventOrganizer,
              label: l10n.afterEventSeeOrganizer,
              variant: CatchButtonVariant.secondary,
              onPressed: onOpenOrganizer,
              fullWidth: true,
            ),
        ];
      },
    );
  }
}

CatchSurfaceColor _surfaceColor(CatchFormat format) => switch (format) {
  CatchFormat.run => CatchSurfaceColor.run,
  CatchFormat.dinner => CatchSurfaceColor.dinner,
  CatchFormat.games => CatchSurfaceColor.games,
  CatchFormat.courts => CatchSurfaceColor.courts,
  CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
};
