import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/self_profile_photo_intent_factory.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_consumer_app/profile/widgets/profile_answer_visibility_section.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_prompt_entry_editor.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The guest's own profile as editable sections, the photos first. It takes the saves and photo
/// actions as callbacks; `ProfileEditor` wires them to the controllers.
class ProfileTabBody extends StatefulWidget {
  const ProfileTabBody({
    super.key,
    required this.data,
    required this.uploadState,
    required this.saver,
    required this.onEditPhoto,
    required this.onReorderPhoto,
  });

  final CatchData<UserProfile> data;
  final PhotoUploadState uploadState;
  final ProfileFieldSaver saver;
  final ValueChanged<SelfProfilePhotoEditorRequest> onEditPhoto;
  final ValueChanged<SelfProfilePhotoReorderIntent> onReorderPhoto;

  @override
  State<ProfileTabBody> createState() => _ProfileTabBodyState();
}

class _ProfileTabBodyState extends State<ProfileTabBody> {
  late final CatchAccordionController _fieldAccordion;

  @override
  void initState() {
    super.initState();
    _fieldAccordion = CatchAccordionController()
      ..addListener(_handleAccordionChanged);
  }

  void _handleAccordionChanged() {
    if (mounted) setState(() {});
  }

  Future<bool> _savePatch(UpdateUserProfilePatch patch) async {
    await widget.saver.saveFields(patch);
    return true;
  }

  String _profileSaveErrorText(BuildContext context, Object error) {
    return appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.profile,
    );
  }

  @override
  void dispose() {
    _fieldAccordion
      ..removeListener(_handleAccordionChanged)
      ..dispose();
    super.dispose();
  }

  // Nothing here has to be filled in, so no field says it is optional.
  @override
  Widget build(BuildContext context) => CatchFormScope(
    limits: const {},
    child: CatchDataBody<UserProfile>(
      lane: CatchPageBodySize.reading,
      data: widget.data,
      sample: sampleSelfProfile,
      sectionsBuilder: (user) {
        final editState = SelfProfileEditTabState.fromProfile(
          l10n: context.l10n,
          user: user,
          today: DateTime.now(),
          uploadState: widget.uploadState,
        );
        const photoActions = SelfProfilePhotoIntentFactory();
        final visiblePromptSlots = editState.promptSlots
            .take(editState.completedPromptCount + 1)
            .toList(growable: false);
        final prompts = [
          for (final slot in visiblePromptSlots)
            ProfilePromptRow(
              slot: slot,
              isExpanded: _fieldAccordion.isExpanded(slot.fieldName),
              onTap: () => _fieldAccordion.toggle(slot.fieldName),
              onSaved: _fieldAccordion.collapse,
              saver: widget.saver,
            ),
        ];

        return [
          ProfilePhotosSection(
            state: editState.photoGrid,
            onSlotTapped: (index) => widget.onEditPhoto(
              photoActions.editorRequest(
                state: editState.photoGrid,
                index: index,
              ),
            ),
            onReorderPhoto: (fromIndex, toIndex) => widget.onReorderPhoto(
              photoActions.reorderIntent(
                fromIndex: fromIndex,
                toIndex: toIndex,
              ),
            ),
          ),
          CatchSection(
            title: context.l10n.userProfileProfileTabTitlePrompts,
            note: context.l10n
                .userProfileProfileTabVisiblecopyCompletedpromptcountOfMaxprofilepromptanswersAnswered(
                  completedPromptCount: editState.completedPromptCount,
                  maxProfilePromptAnswers: maxProfilePromptAnswers,
                ),
            dividers: CatchSectionPlacement.none,
            children: [CatchStack(children: prompts)],
          ),
          CatchFormList<UpdateUserProfilePatch>(
            fieldCopy: catchFieldCopy(context.l10n),
            title: context.l10n.userProfileProfileTabTitleAboutYou,
            rows: editState.aboutSectionRows,
            accordion: _fieldAccordion,
            onSave: _savePatch,
            errorTextBuilder: _profileSaveErrorText,
          ),
          CatchFormList<UpdateUserProfilePatch>(
            fieldCopy: catchFieldCopy(context.l10n),
            title: context.l10n.userProfileProfileTabTitleLifestyle,
            rows: editState.lifestyleRows,
            accordion: _fieldAccordion,
            onSave: _savePatch,
            errorTextBuilder: _profileSaveErrorText,
          ),
          // Who sees the answers above, on the same screen as the answers.
          ProfileAnswerVisibilitySection(user: user, saver: widget.saver),
        ];
      },
    ),
  );
}

class ProfilePromptRow extends StatelessWidget {
  const ProfilePromptRow({
    super.key,
    required this.slot,
    required this.isExpanded,
    required this.onTap,
    required this.onSaved,
    required this.saver,
  });

  final SelfProfilePromptSlotState slot;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onSaved;
  final ProfileFieldSaver saver;

  @override
  Widget build(BuildContext context) {
    final text = slot.displayText;
    return ProfileInlinePromptEntryEditor(
      key: ValueKey('inline-${slot.fieldName}-entry-editor'),
      currentAnswer: text,
      currentPromptId: slot.currentPromptId,
      promptIndex: slot.index,
      availablePromptIds: slot.availablePromptIds,
      fieldName: slot.fieldName,
      isExpanded: isExpanded,
      isAddAffordance: slot.isAddAffordance,
      onTap: onTap,
      onSaved: onSaved,
      saver: saver,
    );
  }
}

class ProfilePhotosSection extends StatelessWidget {
  const ProfilePhotosSection({
    super.key,
    required this.state,
    required this.onSlotTapped,
    required this.onReorderPhoto,
  });

  final SelfProfilePhotoGridState state;
  final void Function(int index) onSlotTapped;
  final void Function(int fromIndex, int toIndex) onReorderPhoto;

  @override
  Widget build(BuildContext context) {
    final completedCount = state.profilePhotos.length;

    return CatchSection(
      title: context.l10n.userProfileProfileTabTitlePhotos,
      note: context.l10n
          .userProfileProfileTabVisiblecopyCompletedcountOfMaximumprofilephotocountAdded(
            completedCount: completedCount,
            maximumProfilePhotoCount: maximumProfilePhotoCount,
          ),
      // Photos have their own shape, so they take no box.
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          children: [
            if (state.error case final error?)
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                title: context.l10n.profilePhotoNotSaved,
                body: appErrorMessage(
                  error,
                  l10n: context.l10n,
                  context: AppErrorContext.profile,
                ),
              ),
            PhotoGrid(
              profilePhotos: state.profilePhotos,
              loadingIndices: state.loadingIndices,
              onSlotTapped: onSlotTapped,
              onReorderPhoto: onReorderPhoto,
            ),
          ],
        ),
      ],
    );
  }
}
