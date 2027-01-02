import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/actions/organizer_follow_controller.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_pages/organizer/organizer_detail_opening_state.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_pages/organizer/organizer_host_contact_controller.dart';
import 'package:catch_pages/organizer/organizer_share.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_pages/profile/finish_profile_first.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrganizerDetailScreen extends ConsumerStatefulWidget {
  const OrganizerDetailScreen({
    super.key,
    required this.organizerId,
    this.initialOrganizer,
  });

  final String organizerId;
  final Organizer? initialOrganizer;

  @override
  ConsumerState<OrganizerDetailScreen> createState() =>
      _OrganizerDetailScreenState();
}

class _OrganizerDetailScreenState extends ConsumerState<OrganizerDetailScreen> {
  /// The host Message was pressed for last; a failure stands over their row.
  String? _messaged;

  /// Counts the presses of Message; only the last one opens a chat.
  int _messagePress = 0;

  @override
  void initState() {
    super.initState();
    // A host looking at their own page is not a guest finding an organizer.
    if (AppConfig.appRole.isHost) return;
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.organizerViewed,
          parameters: {AnalyticsParameters.organizerId: widget.organizerId},
        );
  }

  Future<void> _messageHost(
    BuildContext buttonContext,
    OrganizerHostProfile host,
  ) async {
    final press = ++_messagePress;
    setState(() => _messaged = host.uid);
    final String matchId;
    try {
      matchId = await OrganizerHostContactController.startConversationMutation
          .run(
            ref,
            (tx) => tx
                .get(organizerHostContactControllerProvider.notifier)
                .startConversation(
                  organizerId: widget.organizerId,
                  hostUid: host.uid,
                ),
          );
    } on Object {
      // The notice over their row says why.
      return;
    }
    // Message was pressed again since: that one opens the chat.
    // Nor does a chat open over a page that was opened meanwhile.
    if (!buttonContext.mounted ||
        press != _messagePress ||
        ModalRoute.of(buttonContext)?.isCurrent == false) {
      return;
    }
    unawaited(
      buttonContext.pushNamed(
        Routes.chatScreen.name,
        pathParameters: {'matchId': matchId},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final OrganizerDetailScreen(:organizerId, :initialOrganizer) = widget;
    final vmAsync = ref.watch(organizerDetailViewModelProvider(organizerId));
    // The page shows before this is read, and Message waits for it.
    final profile = ref.watch(watchUserProfileProvider.future);

    final currentUidAsync = ref.watch(uidProvider);
    final currentUidState = catchAsyncStateFromAsyncValue(currentUidAsync);
    final currentUid = currentUidState.value;

    OrganizerFollow? currentMembership;
    if (currentUid != null) {
      final membershipAsync = ref.watch(
        watchOrganizerFollowProvider(organizerId, currentUid),
      );
      final membershipState = catchAsyncStateFromAsyncValue(membershipAsync);
      currentMembership = membershipState.value;
      if (membershipState.hasError) {
        ref
            .read(errorLoggerProvider)
            .logError(
              membershipState.error!,
              membershipState.stackTrace,
              reason: 'Failed to load club membership in club detail',
            );
      }
    }

    keepNewestMutationFailure(ref, [
      OrganizerFollowController.joinMutation,
      OrganizerFollowController.leaveMutation,
      OrganizerFollowController.pushNotificationsMutation,
    ]);
    final joinMutation = ref.watch(OrganizerFollowController.joinMutation);
    final leaveMutation = ref.watch(OrganizerFollowController.leaveMutation);
    final pushMutation = ref.watch(
      OrganizerFollowController.pushNotificationsMutation,
    );
    final messageHostMutation = ref.watch(
      OrganizerHostContactController.startConversationMutation,
    );
    final screenState = HostOrganizerDetailScreenState.fromState(
      viewModel: _catchAsyncState(vmAsync),
      initialOrganizer: organizerDetailInitialOrganizerForRoute(
        organizerId: organizerId,
        initialOrganizer: initialOrganizer,
      ),
      currentUid: currentUid,
      appRole: AppConfig.appRole,
      authResolved: currentUidState.hasData || currentUidState.hasError,
    );

    if (screenState is HostOrganizerDetailContent) {
      // Nothing about plans shows until the organizer has published one.
      final hasMemberships =
          !screenState.isHost &&
          screenState.isAuthenticated &&
          (catchAsyncStateFromAsyncValue(
                ref.watch(
                  watchPublishedHostMembershipPlansProvider(organizerId),
                ),
              ).value?.isNotEmpty ??
              false);
      final now = ref.watch(appClockProvider).now();
      final bodyState = OrganizerDetailBodyState.fromContent(
        screenState,
        now: now,
        hasMemberships: hasMemberships,
        appRole: AppConfig.appRole,
        isMutating: joinMutation.isPending || leaveMutation.isPending,
        organizerPushNotificationsEnabled:
            currentMembership?.pushNotificationsEnabled ?? false,
        isOrganizerPushMutating: pushMutation.isPending,
        pendingHostUid: messageHostMutation.isPending ? _messaged : null,
      );
      void openPage(Uri url) =>
          unawaited(ref.read(externalLinkControllerProvider).openExternal(url));
      Future<void> openOrganizerContact(OrganizerContactAction action) async {
        final links = ref.read(externalLinkControllerProvider);
        if (action.openExternally) {
          await links.openExternal(action.uri);
        } else {
          await links.open(action.uri);
        }
      }

      Future<void> messageHost(
        BuildContext buttonContext,
        OrganizerHostProfile host,
      ) async {
        if (await finishProfileFirst(
          buttonContext,
          profile: profile,
          now: now,
          reason: ProfileCompletionReason.message,
          from: Routes.organizerDetailScreen.path.replaceFirst(
            ':organizerId',
            organizerId,
          ),
        )) {
          return;
        }
        if (!buttonContext.mounted) return;
        await _messageHost(buttonContext, host);
      }

      // A failed follow, or a failed change to its alerts, is said under its
      // button.
      final followFailure =
          failedMutationError(joinMutation) ??
          failedMutationError(leaveMutation) ??
          failedMutationError(pushMutation);
      final messageFailure = failedMutationError(messageHostMutation);
      String say(Object error) => appErrorMessage(
        error,
        l10n: context.l10n,
        context: AppErrorContext.organizer,
      );
      final page = bodyState.page;
      void share(BuildContext buttonContext) => showOrganizerShareCardSheet(
        buttonContext,
        page: page,
        hostName: screenState.organizer?.displayHostName,
        share: ref.read(externalShareControllerProvider),
      );
      final claimPath = page.claimPath;
      // The page's own root is below this, so the window says how wide it is.
      final compact = CatchWindowSize.fromWidth(
        MediaQuery.sizeOf(context).width,
      ).isCompact;
      final followState = bodyState.followState;
      final followMutating = followState?.isMutating ?? false;
      return CatchRoot(
        // The public page always speaks in the guests' voice, also where
        // quiet Host opens it as a preview.
        register: CatchRegister.app,
        child: CatchScreen(
          // A phone's bar sits over the cover until the page scrolls; wider
          // windows keep the tool bar.
          topBar: CatchTopBar(
            variant: compact
                ? CatchTopBarVariant.subject
                : CatchTopBarVariant.tool,
            // A phone's bar names them once the heading has scrolled away;
            // beside a heading in view the bar would only say it again.
            title: compact ? page.name : null,
            back: const CatchTopBarBack(),
            actions: [
              Builder(
                builder: (buttonContext) => CatchIconAction.toolbar(
                  icon: CatchIcons.share,
                  tooltip: context.l10n.organizerPageShare,
                  onPressed: () => share(buttonContext),
                ),
              ),
            ],
          ),
          body: OrganizerDetailBody(
            state: bodyState,
            now: now,
            followError: followFailure == null ? null : say(followFailure),
            messageFailure: switch ((_messaged, messageFailure)) {
              (final hostUid?, final error?) => (
                hostUid: hostUid,
                message: say(error),
              ),
              _ => null,
            },
            onClaim: claimPath == null
                ? null
                : () => openPage(AppConfig.publicSiteUrl.resolve(claimPath)),
            onReport: () =>
                openPage(AppConfig.publicSiteUrl.resolve(page.reportPath)),
            // The page says each failure itself, so nothing is left to catch.
            followHandlers: OrganizerFollowHandlers(
              onSignIn: () => context.go(
                Uri(
                  path: Routes.authScreen.path,
                  queryParameters: {'from': '/organizers/$organizerId'},
                ).toString(),
              ),
              onFollow: followMutating
                  ? null
                  : () {
                      OrganizerFollowController.joinMutation
                          .run(
                            ref,
                            (tx) async => tx
                                .get(organizerFollowControllerProvider.notifier)
                                .join(organizerId),
                          )
                          .ignore();
                    },
              onUnfollow: followMutating
                  ? null
                  : () {
                      OrganizerFollowController.leaveMutation
                          .run(
                            ref,
                            (tx) async => tx
                                .get(organizerFollowControllerProvider.notifier)
                                .leave(organizerId),
                          )
                          .ignore();
                    },
              onToggleNotifications: (enabled) => OrganizerFollowController
                  .pushNotificationsMutation
                  .run(
                    ref,
                    (tx) async => tx
                        .get(organizerFollowControllerProvider.notifier)
                        .setPushNotifications(
                          organizerId: organizerId,
                          enabled: enabled,
                        ),
                  )
                  .ignore(),
            ),
            onEventSelected: (event) {
              // An imported event opens where it is sold, as on the website.
              if (event.soldBy case final seller?) {
                openPage(seller.url);
                return;
              }
              unawaited(
                context.pushNamed(
                  _eventDetailRouteName(bodyState.eventRouteTarget),
                  pathParameters: {
                    context.l10n.organizersOrganizerDetailScreenBodyOrganizerid:
                        organizerId,
                    context.l10n.organizersOrganizerDetailScreenBodyEventid:
                        event.eventId,
                  },
                ),
              );
            },
            onViewHostProfile: (hostUid) => context.pushNamed(
              Routes.publicProfileScreen.name,
              pathParameters: {
                context.l10n.organizersOrganizerDetailScreenBodyUid: hostUid,
              },
            ),
            onMessageHost: messageHost,
            onLinkSelected: (link) => openPage(link.url),
            onContactSelected: openOrganizerContact,
          ),
        ),
      );
    }

    final loading = screenState is HostOrganizerDetailLoading;
    final opening = loading ? screenState.opening : null;
    // The page's own root is below this, so the window says how wide it is.
    final compact = CatchWindowSize.fromWidth(
      MediaQuery.sizeOf(context).width,
    ).isCompact;
    return CatchRoot(
      // The page it opens speaks in the guests' voice, so its name does too.
      register: loading ? CatchRegister.app : null,
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: loading && compact
              ? CatchTopBarVariant.subject
              : CatchTopBarVariant.tool,
          title: compact ? opening?.name : null,
          back: const CatchTopBarBack(),
        ),
        body: switch (screenState) {
          HostOrganizerDetailLoading(:final opening) =>
            OrganizerDetailBody.loading(
              opening: opening,
              state: organizerDetailOpeningState(
                opening: opening,
                appRole: AppConfig.appRole,
                now: ref.watch(appClockProvider).now(),
              ),
            ),
          HostOrganizerDetailError(:final error, :final retryIntent) =>
            CatchLocalizedErrorState(
              error,
              context: AppErrorContext.organizer,
              onRetry: () {
                switch (retryIntent) {
                  case HostOrganizerDetailRetryIntent.reloadDetail:
                    ref.retryFailedReads(
                      error,
                      composition: organizerDetailViewModelProvider(
                        organizerId,
                      ),
                    );
                }
              },
            ),
          HostOrganizerDetailNotFound() => CatchEmptyState(
            title: AppConfig.appRole.isHost
                ? context.l10n.pagePreviewUnavailableTitle
                : context
                      .l10n
                      .organizersOrganizerDetailScreenTitleOrganizerNotFound,
            message: AppConfig.appRole.isHost
                ? context.l10n.pagePreviewUnavailableOrganizer
                : context
                      .l10n
                      .organizersOrganizerDetailScreenMessageThisOrganizerIsNo,
            icon: CatchIcons.noResults,
            actions: const [CatchErrorBackButton()],
          ),
          HostOrganizerDetailContent() => const SizedBox.shrink(),
        },
      ),
    );
  }
}

String _eventDetailRouteName(OrganizerDetailEventRouteTarget target) {
  return switch (target) {
    OrganizerDetailEventRouteTarget.consumerEventDetail =>
      Routes.eventDetailScreen.name,
    OrganizerDetailEventRouteTarget.hostEventDetail =>
      Routes.hostAppEventDetailScreen.name,
  };
}

CatchAsyncState<T> _catchAsyncState<T>(AsyncValue<T> value) {
  return catchAsyncStateFromAsyncValue(value);
}
