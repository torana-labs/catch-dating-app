import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/organizers/actions/organizer_follow_controller.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_follow_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer_follow.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_dating_app/pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_dating_app/pages/organizer/organizer_host_contact_controller.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_share_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrganizerDetailScreen extends ConsumerWidget {
  const OrganizerDetailScreen({
    super.key,
    required this.organizerId,
    this.initialOrganizer,
  });

  final String organizerId;
  final Organizer? initialOrganizer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vmAsync = ref.watch(organizerDetailViewModelProvider(organizerId));

    final currentUidAsync = ref.watch(uidProvider);
    final currentUidState = catchAsyncStateFromAsyncValue(currentUidAsync);
    final currentUid = currentUidState.value;

    final currentUserProfileAsync = ref.watch(watchUserProfileProvider);
    final currentUserProfileState = catchAsyncStateFromAsyncValue(
      currentUserProfileAsync,
    );
    final currentUserProfile = currentUserProfileState.value;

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

    if (currentUserProfileState.hasError) {
      ref
          .read(errorLoggerProvider)
          .logError(
            currentUserProfileState.error!,
            currentUserProfileState.stackTrace,
            reason: 'Failed to load user profile in club detail',
          );
    }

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
      currentUserProfile: currentUserProfile,
      currentMembership: currentMembership,
      appRole: AppConfig.appRole,
      authResolved: currentUidState.hasData || currentUidState.hasError,
    );

    if (screenState is HostOrganizerDetailContent) {
      final bodyState = OrganizerDetailBodyState.fromContent(
        screenState,
        appRole: AppConfig.appRole,
        isMutating: joinMutation.isPending || leaveMutation.isPending,
        organizerPushNotificationsEnabled:
            currentMembership?.pushNotificationsEnabled ?? false,
        isOrganizerPushMutating: pushMutation.isPending,
        isMessageHostPending: messageHostMutation.isPending,
      );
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
        Organizer organizer,
        OrganizerHostProfile host,
      ) async {
        final matchId = await OrganizerHostContactController
            .startConversationMutation
            .run(
              ref,
              (tx) => tx
                  .get(organizerHostContactControllerProvider.notifier)
                  .startConversation(
                    organizerId: organizer.id,
                    hostUid: host.uid,
                  ),
            );
        if (!buttonContext.mounted) return;
        unawaited(
          buttonContext.pushNamed(
            Routes.chatScreen.name,
            pathParameters: {'matchId': matchId},
          ),
        );
      }

      listenToCatchMutationErrors(
        context,
        ref,
        mutations: [
          OrganizerFollowController.joinMutation,
          OrganizerFollowController.leaveMutation,
          OrganizerFollowController.pushNotificationsMutation,
          OrganizerHostContactController.startConversationMutation,
        ],
      );
      final organizer = bodyState.organizer;
      void share(BuildContext buttonContext) => showOrganizerShareCardSheet(
        buttonContext,
        organizer: organizer,
        share: ref.read(externalShareControllerProvider),
      );
      final followMutating = bodyState.isMutating;
      return CatchRoot(
        child: CatchScreen(
          // A phone's bar sits over the cover until the page scrolls; wider
          // windows keep the tool bar.
          topBar: CatchTopBar(
            variant:
                CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact
                ? CatchTopBarVariant.subject
                : CatchTopBarVariant.tool,
            title: organizer.name,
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
            now: ref.watch(appClockProvider).now(),
            followHandlers: OrganizerFollowHandlers(
              onSignIn: () => context.go(
                Uri(
                  path: Routes.authScreen.path,
                  queryParameters: {'from': '/organizers/${organizer.id}'},
                ).toString(),
              ),
              onFollow: followMutating
                  ? null
                  : () => OrganizerFollowController.joinMutation.run(
                      ref,
                      (tx) async => tx
                          .get(organizerFollowControllerProvider.notifier)
                          .join(organizer.id),
                    ),
              onUnfollow: followMutating
                  ? null
                  : () => OrganizerFollowController.leaveMutation.run(
                      ref,
                      (tx) async => tx
                          .get(organizerFollowControllerProvider.notifier)
                          .leave(organizer.id),
                    ),
              onToggleNotifications: () =>
                  OrganizerFollowController.pushNotificationsMutation.run(
                    ref,
                    (tx) async => tx
                        .get(organizerFollowControllerProvider.notifier)
                        .setPushNotifications(
                          organizerId: organizer.id,
                          enabled: !bodyState.organizerPushNotificationsEnabled,
                        ),
                  ),
              onShare: () => share(context),
            ),
            onEventSelected: (event) => context.pushNamed(
              _eventDetailRouteName(bodyState.eventRouteTarget),
              pathParameters: {
                context.l10n.organizersOrganizerDetailScreenBodyOrganizerid:
                    organizer.id,
                context.l10n.organizersOrganizerDetailScreenBodyEventid:
                    event.id,
              },
              extra: event,
            ),
            onViewHostProfile: (hostUid) => context.pushNamed(
              Routes.publicProfileScreen.name,
              pathParameters: {
                context.l10n.organizersOrganizerDetailScreenBodyUid: hostUid,
              },
            ),
            onMessageHost: (buttonContext, host) =>
                messageHost(buttonContext, organizer, host),
            onContactSelected: openOrganizerContact,
          ),
        ),
      );
    }

    return CatchRoot(
      child: CatchScreen(
        topBar: const CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(),
        ),
        body: switch (screenState) {
          HostOrganizerDetailLoading() => const CatchStateViewport.loading(
            accountForBottomOverlay: false,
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
          HostOrganizerDetailNotFound() => CatchErrorState(
            title: context
                .l10n
                .organizersOrganizerDetailScreenTitleOrganizerNotFound,
            message: context
                .l10n
                .organizersOrganizerDetailScreenMessageThisOrganizerIsNo,
            icon: CatchIcons.people,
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
