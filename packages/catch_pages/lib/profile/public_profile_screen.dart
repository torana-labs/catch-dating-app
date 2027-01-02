import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_surface.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_pages/profile/public_profile_controller.dart';
import 'package:catch_pages/profile/public_profile_screen_state.dart';
import 'package:catch_pages/profile/public_profile_screen_view_model.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_safety/parts/block_user_dialog.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.uid,
    this.initialProfile,
    this.sharedRunTitle,
    this.onEditOwn,
  });

  final String uid;
  final PublicProfile? initialProfile;
  final String? sharedRunTitle;

  /// Opens profile editing from the viewer's own profile; null where the app
  /// has no such page.
  final VoidCallback? onEditOwn;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  final _headerKey = GlobalKey();
  final _bodyKey = GlobalKey();

  /// Whether the photo card, which names the person, has scrolled away.
  bool _headerPassed = false;

  bool _onScroll(ScrollNotification notification) {
    final header = _headerKey.currentContext?.findRenderObject();
    final body = _bodyKey.currentContext?.findRenderObject();
    if (header is! RenderBox || body is! RenderBox) return false;
    final bottom = header.localToGlobal(
      Offset(0, header.size.height),
      ancestor: body,
    );
    final passed = bottom.dy <= 0;
    if (passed != _headerPassed) setState(() => _headerPassed = passed);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final screenState = ref.watch(
      publicProfileScreenStateProvider(
        PublicProfileScreenStateArgs(
          uid: widget.uid,
          initialProfile: widget.initialProfile,
          sharedRunTitle: widget.sharedRunTitle,
        ),
      ),
    );
    final profile = screenState.profile;

    Future<void> confirmBlock(PublicProfile profile) async {
      final confirmed = await showBlockUserDialog(
        context: context,
        name: profile.name,
      );
      if (confirmed != true) return;
      if (!context.mounted) return;

      PublicProfileController.blockUserMutation
          .run(
            ref,
            (tx) => tx
                .get(publicProfileControllerProvider.notifier)
                .blockUser(targetUserId: profile.uid),
          )
          .ignore();
    }

    Future<void> report(PublicProfile profile) => showPersonReportSheet(
      context,
      name: profile.name,
      onSend: (reason) => PublicProfileController.reportUserMutation.run(
        ref,
        (tx) => tx
            .get(publicProfileControllerProvider.notifier)
            .reportUser(targetUserId: profile.uid, reason: reason),
      ),
    );

    ref.listen(PublicProfileController.blockUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        if (profile != null) {
          showCatchNotice(
            context,
            context.l10n
                .publicProfilePublicProfileScreenVisiblecopyNameHasBeenBlocked(
                  name: profile.name,
                ),
          );
        }
        CatchWorkspaceBackScope.goBack(context);
      }
    });

    ref.listen(PublicProfileController.reportUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        showCatchNotice(
          context,
          context
              .l10n
              .publicProfilePublicProfileScreenVisiblecopyReportSubmitted,
        );
      }
    });

    // A report that fails says so in its own sheet.
    final block = ref.watch(PublicProfileController.blockUserMutation);
    final safety = screenState.enableSafetyActions && profile != null;
    return CatchRoot(
      // The profile scrolls in its own pane, as it does in a card, and every
      // other state is put in one, so the pane is the page's one scroll.
      child: CatchScreen.fixed(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          // Beside the card the bar would only say the name again.
          title:
              screenState.title(context.l10n) ??
              (_headerPassed ? profile?.name : null),
          back: const CatchTopBarBack(),
          action: screenState.isOwn && widget.onEditOwn != null
              ? CatchTopBarAction(
                  label: context.l10n.publicProfileOwnEdit,
                  onPressed: widget.onEditOwn,
                )
              : block.isPending && screenState.showSafetyActions
              // Pressed in the menu, which has closed by then.
              ? CatchTopBarAction(
                  label:
                      context.l10n.publicProfilePublicProfileScreenLabelBlock,
                  status: CatchButtonStatus.loading,
                  onPressed: () {},
                )
              : null,
          actions: [
            if (screenState.showSafetyActions && !block.isPending)
              CatchActionMenu<VoidCallback>(
                key: const ValueKey<String>('public-profile-menu'),
                tooltip: context.l10n.publicProfileActions,
                onSelected: (run) => run(),
                items: [
                  CatchActionMenuItem(
                    value: () {
                      if (safety) unawaited(report(profile));
                    },
                    label: context
                        .l10n
                        .publicProfilePublicProfileScreenLabelReport,
                    icon: CatchIcons.flag,
                  ),
                  CatchActionMenuItem(
                    value: () {
                      if (safety) unawaited(confirmBlock(profile));
                    },
                    label:
                        context.l10n.publicProfilePublicProfileScreenLabelBlock,
                    icon: CatchIcons.block,
                    isDestructive: true,
                  ),
                ],
              ),
          ],
        ),
        // Block is in the menu, which has closed by then, so what failed
        // stands at the bottom, in view wherever the profile is scrolled to.
        dock: block.hasError
            ? CatchDock.custom(
                child: CatchLocalizedErrorBanner.mutation(
                  mutation: block,
                  context: AppErrorContext.profile,
                ),
              )
            : null,
        body: NotificationListener<ScrollNotification>(
          key: _bodyKey,
          onNotification: _onScroll,
          child: PublicProfileScreenBody(
            state: screenState,
            headerKey: _headerKey,
            onBack: () => unawaited(Navigator.of(context).maybePop()),
            onRetry:
                screenState.retryIntent ==
                    PublicProfileRetryIntent.reloadProfile
                ? () => ref.invalidate(
                    watchPublicProfileProvider(screenState.uid),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class PublicProfileScreenBody extends StatelessWidget {
  const PublicProfileScreenBody({
    super.key,
    required this.state,
    this.headerKey,
    this.onRetry,
    this.onBack,
  });

  final PublicProfileScreenState state;
  final Key? headerKey;
  final VoidCallback? onRetry;

  /// Leaves a profile that is gone.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.status == PublicProfileRouteStatus.ready) {
      return PublicProfileBody(
        profile: state.profile!,
        headerKey: headerKey,
        viewerProfile: state.viewerProfileForSurface,
        sharedRunTitle: state.sharedRunTitle,
      );
    }
    return CatchPane(
      child: CatchDataBody<ProfileView>(
        lane: CatchPageBodySize.reading,
        data: switch (state.status) {
          PublicProfileRouteStatus.error => catchDataFailed(
            context,
            state.error!,
            failed: l10n.coreAppErrorMessageVisiblecopyProfileUnavailable,
            errorContext: AppErrorContext.profile,
            onRetry: onRetry,
          ),
          PublicProfileRouteStatus.unavailable => CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.noResults,
              title:
                  l10n.publicProfilePublicProfileScreenTitleProfileUnavailable,
              actions: [
                CatchButton(label: l10n.sharedActionGoBack, onPressed: onBack),
              ],
            ),
          ),
          _ => const CatchData.loading(),
        },
        sample: sampleProfileView,
        sectionsBuilder: (view) => [
          ProfileHeader(data: view),
          for (final section in view.sections) ProfileSection(section: section),
        ],
      ),
    );
  }
}

class PublicProfileBody extends StatelessWidget {
  const PublicProfileBody({
    super.key,
    required this.profile,
    this.headerKey,
    this.viewerProfile,
    this.sharedRunTitle,
  });

  final PublicProfile profile;
  final Key? headerKey;
  final UserProfile? viewerProfile;
  final String? sharedRunTitle;

  @override
  Widget build(BuildContext context) {
    return ProfileSurface(
      profile: profile,
      mode: ProfileSurfaceMode.publicProfile,
      headerKey: headerKey,
      viewerProfile: viewerProfile?.uid == profile.uid ? null : viewerProfile,
      sharedRunTitle: sharedRunTitle,
    );
  }
}
