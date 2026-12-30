import 'package:catch_consumer_app/profile/profile_editor.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state_provider.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The guest's own profile to edit, pushed from the You tab's Edit link:
/// photos, prompts and the details about them.
class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(selfProfileScreenStateProvider);

    ref.listen(photoUploadControllerProvider, (_, upload) {
      final uploadError = upload.uploadError;
      // The mapped copy ("That image is too large") beats a generic line.
      if (uploadError != null) {
        showCatchNoticeError(
          context,
          uploadError,
          errorContext: AppErrorContext.profile,
        );
      }
    });

    final Widget body = switch (state.status) {
      SelfProfileRouteStatus.loading => const ProfileTabSkeleton(),
      SelfProfileRouteStatus.error => CatchLocalizedErrorState(
        state.error!,
        title: l10n.loadFailedYourProfile,
        context: AppErrorContext.profile,
        onRetry: () => ref.invalidate(watchUserProfileProvider),
      ),
      SelfProfileRouteStatus.unavailable => CatchPageBody.screen(
        body: CatchEmptyState.because(
          CatchEmptyReason.needsFirst(
            title: l10n.afterEventNeedsProfileAction,
            message: l10n.emptyYouNoProfileYetBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('profile-edit-set-up'),
              label: l10n.emptyEditProfileNoProfileYetAction,
              onPressed: () => context.push(
                profileCompletionLocation(from: Routes.profileEditScreen.path),
              ),
            ),
          ),
          icon: CatchIcons.person,
        ),
        children: const [],
      ),
      SelfProfileRouteStatus.ready => ProfileEditor(
        user: state.user!,
        uploadState: state.uploadState,
        builder: (context, children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    };

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('profile-edit-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.youProfileTitle,
          back: CatchTopBarBack(label: l10n.youBack),
        ),
        body: body,
      ),
    );
  }
}
