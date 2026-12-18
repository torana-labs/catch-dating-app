import 'dart:async';

import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/profile/shared/profile_photo_editor_screen.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_controller.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingPhotosBody extends ConsumerWidget {
  const OnboardingPhotosBody({
    super.key,
    required this.frame,
    this.profileCompletionOnly = false,
  });

  final SetupStepFrame frame;
  final bool profileCompletionOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileState = catchAsyncStateFromAsyncValue(
      ref.watch(watchUserProfileProvider),
    );
    final profilePhotos =
        profileState.value?.effectiveProfilePhotos ?? const [];
    final uploadState = ref.watch(photoUploadControllerProvider);
    final state = OnboardingPhotosState.from(
      profilePhotos: profilePhotos,
      loadingIndices: uploadState.loadingIndices,
      profileCompletionOnly: profileCompletionOnly,
    );

    ref.listen(photoUploadControllerProvider, (_, state) {
      if (state.uploadError != null) {
        showCatchNotice(
          context,
          context.l10n.onboardingPhotosPageVisiblecopyUploadFailedPleaseTry,
          dedupeKey: 'onboarding.photo-upload-failed',
          tone: CatchNoticeTone.danger,
        );
      }
    });

    return OnboardingPhotosStep(
      frame: frame,
      state: state,
      callbacks: OnboardingPhotosCallbacks(
        onContinue: state.canContinue
            ? () => ref
                  .read(onboardingControllerProvider.notifier)
                  .goToStepAndSaveDraft(OnboardingStep.prompts)
            : null,
        onSlotTapped: (intent) {
          unawaited(
            openProfilePhotoEditor(
              context: context,
              ref: ref,
              index: intent.index,
              photo: intent.photo,
              canDelete: intent.canDelete,
            ),
          );
        },
        onDeletePhoto: (index) {
          unawaited(
            PhotoUploadController.uploadPhotoMutation.run(ref, (tx) async {
              await tx
                  .get(photoUploadControllerProvider.notifier)
                  .deletePhoto(index);
            }),
          );
        },
        onReorderPhoto: (fromIndex, toIndex) {
          unawaited(
            PhotoUploadController.uploadPhotoMutation.run(ref, (tx) async {
              await tx
                  .get(photoUploadControllerProvider.notifier)
                  .reorderPhoto(fromIndex: fromIndex, toIndex: toIndex);
            }),
          );
        },
      ),
    );
  }
}

class OnboardingPhotosStep extends StatelessWidget {
  const OnboardingPhotosStep({
    super.key,
    required this.frame,
    required this.state,
    required this.callbacks,
  });

  final SetupStepFrame frame;
  final OnboardingPhotosState state;
  final OnboardingPhotosCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final continueHint = state.continueHint(context.l10n);

    return SetupStepScreen(
      frame: frame,
      dock: CatchDock(
        primary: CatchDockAction(
          label: context.l10n.onboardingPhotosPageLabelContinue,
          onPressed: callbacks.onContinue,
        ),
        footer: continueHint == null
            ? null
            : CatchText(
                continueHint,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
                align: TextAlign.center,
              ),
      ),
      children: [
        CatchSectionList(
          emptyStateOmitted: true,
          gap: CatchSpacing.s3,
          children: [
            CatchSection.plain(
              child: PhotoGrid(
                profilePhotos: state.profilePhotos,
                loadingIndices: state.loadingIndices,
                canDeletePhotos: state.canDeletePhotos,
                onSlotTapped: (index) =>
                    callbacks.onSlotTapped(state.slotIntent(index)),
                onDeletePhoto: callbacks.onDeletePhoto,
                onReorderPhoto: callbacks.onReorderPhoto,
              ),
            ),
            CatchSection.plain(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    CatchIcons.instant,
                    size: CatchIconSize.xs,
                    color: t.accent,
                  ),
                  gapW8,
                  Expanded(
                    child: CatchText(
                      state.supportingCopy(context.l10n),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
