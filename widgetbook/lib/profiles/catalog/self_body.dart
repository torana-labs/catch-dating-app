import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_editors.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_consumer_app/profile/you_body.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_dating_app/contexts/profiles/domain/profile_insights.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/contexts/profiles/profiles.dart'
    show UpdateUserProfilePatch;
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/design_fixtures/utility_surface_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

final _longContentViewer = ProfileSurfaceFixtures.longContentViewer;

@widgetbook.UseCase(
  name: 'Self tab body states',
  type: ProfileScreen,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileScreenSelfTabBodyStates(BuildContext context) {
  const idleUploadState = widgetbookProfileIdlePhotoUploadState;

  return WidgetbookProfileProfileCatalog(
    title: 'ProfileScreen tab body',
    contractId: 'screen.profile.self.tab_body',
    children: [
      WidgetbookProfileStateCard(
        label: 'loading tab shell',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: WidgetbookProfileProfileScreenTabBodyPreview(
            state: SelfProfileScreenState(
              status: SelfProfileRouteStatus.loading,
              uploadState: idleUploadState,
              mutationMode: SelfProfileMutationMode.idle,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'load error',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileSheetPreviewHeight,
          child: WidgetbookProfileProfileScreenTabBodyPreview(
            state: SelfProfileScreenState(
              status: SelfProfileRouteStatus.error,
              error: StateError('Profile failed'),
              uploadState: idleUploadState,
              mutationMode: SelfProfileMutationMode.idle,
              retryIntent: SelfProfileRetryIntent.reloadProfile,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'profile unavailable',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileSheetPreviewHeight,
          child: WidgetbookProfileProfileScreenTabBodyPreview(
            state: SelfProfileScreenState(
              status: SelfProfileRouteStatus.unavailable,
              uploadState: idleUploadState,
              mutationMode: SelfProfileMutationMode.idle,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'ready edit tab',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: WidgetbookProfileProfileScreenTabBodyPreview(
            state: SelfProfileScreenState.fromAsync(
              profileState: CatchAsyncState.data(widgetbookProfileViewer),
              today: ProfileSurfaceFixtures.now,
              uploadState: idleUploadState,
              uploadMutationPending: false,
              saveMutationPending: false,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Self section states',
  type: ProfileScreen,
  path: '[P1 product surfaces]/Profiles',
)
Widget profileScreenSelfSectionStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'Profile sections',
    contractId: 'screen.profile.self sections',
    children: [
      WidgetbookProfileStateCard(
        label: 'edit tab complete profile',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileExpandedPreviewHeight,
          child: ProfileTabBody(
            user: widgetbookProfileViewer,
            uploadState: widgetbookProfileIdlePhotoUploadState,
            builder: (context, children) => ListView(
              key: const ValueKey('profile-tab-scroll-view'),
              padding: CatchInsets.pageBody.copyWith(left: 0, right: 0),
              children: children,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'edit tab incomplete profile',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: ProfileTabBody(
            user: widgetbookProfileIncompleteViewer,
            uploadState: widgetbookProfileIdlePhotoUploadState,
            builder: (context, children) => ListView(
              key: const ValueKey('profile-tab-scroll-view'),
              padding: CatchInsets.pageBody.copyWith(left: 0, right: 0),
              children: children,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'photo grid loading and delete disabled',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
          child: Padding(
            padding: CatchInsets.content,
            child: PhotoGrid(
              profilePhotos:
                  widgetbookProfileIncompleteViewer.effectiveProfilePhotos,
              loadingIndices: const {1},
              canDeletePhotos: false,
              onSlotTapped: (_) {},
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'inline editor variants',
        child: const WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: _InlineEditorVariants(),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'long content and text scale',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileEditorPreviewHeight,
          child: WidgetbookMediaOverride(
            textScaler: const TextScaler.linear(1.45),
            child: ProfileTabBody(
              user: _longContentViewer,
              uploadState: widgetbookProfileIdlePhotoUploadState,
              builder: (context, children) => ListView(
                key: const ValueKey('profile-tab-scroll-view'),
                padding: CatchInsets.pageBody.copyWith(left: 0, right: 0),
                children: children,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

final _youContent = YouState(
  status: YouStatus.content,
  user: widgetbookProfileViewer,
  age: 29,
  upcomingCount: 2,
  savedCount: 1,
  lastPayment: youLastPayment(UtilitySurfaceFixtures.payments),
  paymentsLoaded: true,
  quality: _youQuality,
);

const _youQuality = ProfileQualitySummary(
  score: 72,
  completedItems: 4,
  totalItems: 6,
  suggestions: [
    ProfileQualitySuggestion(ProfileQualitySuggestionKind.photoPrompts),
    ProfileQualitySuggestion(ProfileQualitySuggestionKind.lifestyleDetail),
  ],
);

const _youQualityNew = ProfileQualitySummary(
  score: 10,
  completedItems: 1,
  totalItems: 6,
  suggestions: [
    ProfileQualitySuggestion(ProfileQualitySuggestionKind.photos),
    ProfileQualitySuggestion(ProfileQualitySuggestionKind.profilePrompts),
    ProfileQualitySuggestion(ProfileQualitySuggestionKind.photoPrompts),
  ],
);

void _ignoreDestination(YouDestination _) {}

void _ignoreTap() {}

@widgetbook.UseCase(
  name: 'You body states',
  type: YouBody,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youBodyStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'YouBody',
    contractId: 'screen.profile.self.you_body',
    children: [
      for (final (label, state) in [
        ('loading', const YouState.loading()),
        ('content', _youContent),
        (
          'nothing booked, saved or paid',
          YouState(
            status: YouStatus.content,
            user: widgetbookProfileIncompleteViewer,
            upcomingCount: 0,
            savedCount: 0,
            paymentsLoaded: true,
            quality: _youQualityNew,
          ),
        ),
        ('profile not finished', const YouState(status: YouStatus.unavailable)),
        (
          'load error',
          YouState(
            status: YouStatus.error,
            error: StateError('Profile failed'),
          ),
        ),
      ])
        WidgetbookProfileStateCard(
          label: label,
          child: WidgetbookProfileSectionFrame(
            height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
            child: YouBody(
              state: state,
              onOpen: _ignoreDestination,
              onRetry: _ignoreTap,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Identity states',
  type: YouIdentity,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youIdentityStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'YouIdentity',
    contractId: 'screen.profile.self.you_identity',
    children: [
      WidgetbookProfileStateCard(
        label: 'complete profile',
        child: YouIdentity(
          user: widgetbookProfileViewer,
          age: 29,
          onEdit: _ignoreTap,
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'no birthday or photo yet',
        child: YouIdentity(
          user: widgetbookProfileIncompleteViewer,
          age: null,
          onEdit: _ignoreTap,
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'long content',
        child: YouIdentity(
          user: _longContentViewer,
          age: 34,
          onEdit: _ignoreTap,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Profile strength states',
  type: YouStrengthSection,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youProfileStrengthStates(BuildContext context) {
  return const WidgetbookProfileProfileCatalog(
    title: 'YouStrengthSection',
    contractId: 'screen.profile.self.you_strength',
    children: [
      WidgetbookProfileStateCard(
        label: 'new profile, three suggestions',
        child: YouStrengthSection(quality: _youQualityNew, onEdit: _ignoreTap),
      ),
      WidgetbookProfileStateCard(
        label: 'nearly there',
        child: YouStrengthSection(quality: _youQuality, onEdit: _ignoreTap),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Place rows states',
  type: YouPlaceList,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youPlacesStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'YouPlaceList',
    contractId: 'screen.profile.self.you_places',
    children: [
      WidgetbookProfileStateCard(
        label: 'counts and last payment',
        child: YouPlaceList(state: _youContent, onOpen: _ignoreDestination),
      ),
      const WidgetbookProfileStateCard(
        label: 'listeners still loading',
        child: YouPlaceList(
          state: YouState(status: YouStatus.content),
          onOpen: _ignoreDestination,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Skeleton states',
  type: YouSkeleton,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youSkeletonStates(BuildContext context) {
  return const WidgetbookProfileProfileCatalog(
    title: 'YouSkeleton',
    contractId: 'screen.profile.self.you_skeleton',
    children: [
      WidgetbookProfileStateCard(
        label: 'loading',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: YouSkeleton(),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Edit screen states',
  type: ProfileEditScreen,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget profileEditScreenStates(BuildContext context) {
  const idleUploadState = widgetbookProfileIdlePhotoUploadState;

  return WidgetbookProfileProfileCatalog(
    title: 'ProfileEditScreen',
    contractId: 'screen.profile.self.edit_screen',
    children: [
      WidgetbookProfileStateCard(
        label: 'loading',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
          child: WidgetbookProfileEditScreenPreview(
            state: SelfProfileScreenState(
              status: SelfProfileRouteStatus.loading,
              uploadState: idleUploadState,
              mutationMode: SelfProfileMutationMode.idle,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'ready',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileExpandedPreviewHeight,
          child: WidgetbookProfileEditScreenPreview(
            state: SelfProfileScreenState.fromAsync(
              profileState: CatchAsyncState.data(widgetbookProfileViewer),
              today: ProfileSurfaceFixtures.now,
              uploadState: idleUploadState,
              uploadMutationPending: false,
              saveMutationPending: false,
            ),
          ),
        ),
      ),
    ],
  );
}

class _InlineEditorVariants extends StatefulWidget {
  const _InlineEditorVariants();

  @override
  State<_InlineEditorVariants> createState() => _InlineEditorVariantsState();
}

class _InlineEditorVariantsState extends State<_InlineEditorVariants> {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: CatchInsets.content,
      children: [
        const ProfileInlineRelationshipGoalChoiceEntryEditor(),
        gapH12,
        const ProfileInlineLanguageMultiChoiceEntryEditor(),
        gapH12,
        ProfileInlineRangeEditor(
          icon: CatchIcons.activity,
          title: 'Pace',
          minimumContract: CatchContractConstraints
              .updateUserProfilePatchActivityPreferencesRunningPaceMinSecsPerKm,
          maximumContract: CatchContractConstraints
              .updateUserProfilePatchActivityPreferencesRunningPaceMaxSecsPerKm,
          value: '5:15-6:30 min/km',
          currentMin: 315,
          currentMax: 390,
          sliderMin: 240,
          sliderMax: 540,
          divisions: 20,
          labelText: widgetbookProfilePaceLabel,
          isExpanded: true,
          onTap: () {},
          onSaved: () {},
          onCancel: () {},
          patchForRange: (min, max) => UpdateUserProfilePatch(
            activityPreferences: ActivityPreferences(
              running: RunningPreferences(
                paceMinSecsPerKm: min,
                paceMaxSecsPerKm: max,
                version: currentRunPreferencesVersion,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
