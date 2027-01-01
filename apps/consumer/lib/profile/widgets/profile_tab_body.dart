import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/self_profile_photo_intent_factory.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_consumer_app/profile/widgets/profile_answer_visibility_section.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_choice_editor.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_prompt_entry_editor.dart';
import 'package:catch_kernel/labelled.dart';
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

export 'package:catch_consumer_app/profile/widgets/profile_tab_skeleton.dart';

/// The guest's own profile as editable sections, the photos first. It takes the saves and photo
/// actions as callbacks; `ProfileEditor` wires them to the controllers.
class ProfileTabBody extends StatefulWidget {
  const ProfileTabBody({
    super.key,
    required this.user,
    required this.uploadState,
    required this.saver,
    required this.onEditPhoto,
    required this.onReorderPhoto,
  });

  final UserProfile user;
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

  Future<bool> _saveAboutPatch(UpdateUserProfilePatch patch) async {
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

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final uploadState = widget.uploadState;
    final editState = SelfProfileEditTabState.fromProfile(
      l10n: context.l10n,
      user: user,
      today: DateTime.now(),
      uploadState: uploadState,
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
          onCancel: _fieldAccordion.collapse,
          saver: widget.saver,
        ),
    ];

    // Nothing here has to be filled in, so no field says it is optional.
    return CatchFormScope(
      limits: const {},
      child: CatchPageBody.sections([
        ProfilePhotosSection(
          state: editState.photoGrid,
          onSlotTapped: (index) => widget.onEditPhoto(
            photoActions.editorRequest(
              state: editState.photoGrid,
              index: index,
            ),
          ),
          onReorderPhoto: (fromIndex, toIndex) => widget.onReorderPhoto(
            photoActions.reorderIntent(fromIndex: fromIndex, toIndex: toIndex),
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
          onSave: _saveAboutPatch,
          errorTextBuilder: _profileSaveErrorText,
        ),
        CatchSection(
          title: context.l10n.userProfileProfileTabTitleLifestyle,
          children: [
            for (final row in editState.lifestyleRows)
              ProfileFieldRow(
                descriptor: row,
                isExpanded: _fieldAccordion.isExpanded,
                onToggle: _fieldAccordion.toggle,
                onSaved: _fieldAccordion.collapse,
                onCancel: _fieldAccordion.collapse,
                saver: widget.saver,
              ),
          ],
        ),
        // Who sees the answers above, on the same screen as the answers.
        ProfileAnswerVisibilitySection(user: widget.user, saver: widget.saver),
      ], lane: CatchPageBodySize.reading),
    );
  }
}

class ProfileFieldRow extends StatelessWidget {
  const ProfileFieldRow({
    super.key,
    required this.descriptor,
    required this.isExpanded,
    required this.onToggle,
    required this.onSaved,
    required this.onCancel,
    required this.saver,
  });

  final SelfProfileSingleChoiceFieldRowDescriptor descriptor;
  final bool Function(String fieldId) isExpanded;
  final ValueChanged<String> onToggle;
  final VoidCallback onSaved;
  final VoidCallback onCancel;
  final ProfileFieldSaver saver;

  @override
  Widget build(BuildContext context) {
    return descriptor.map(
      <T extends Labelled>(descriptor) => ProfileSingleEnumRow<T>(
        icon: descriptor.icon,
        label: descriptor.label,
        values: descriptor.values,
        value: descriptor.value,
        fieldName: descriptor.fieldName,
        contract: descriptor.contract,
        contractValue: descriptor.contractValue,
        patchForValue: descriptor.patchForValue,
        emptyValueText: descriptor.emptyValueText,
        allowEmptySelection: descriptor.allowEmptySelection,
        showOptionalLabel: descriptor.showOptionalLabel,
        isExpanded: isExpanded(descriptor.fieldName),
        onTap: () => onToggle(descriptor.fieldName),
        onSaved: onSaved,
        onCancel: onCancel,
        saver: saver,
      ),
    );
  }
}

class ProfileSingleEnumRow<T extends Labelled> extends StatelessWidget {
  const ProfileSingleEnumRow({
    super.key,
    required this.icon,
    required this.label,
    required this.values,
    required this.fieldName,
    required this.patchForValue,
    required this.contract,
    required this.contractValue,
    required this.isExpanded,
    required this.onTap,
    required this.onSaved,
    required this.onCancel,
    required this.saver,
    this.value,
    this.emptyValueText,
    this.allowEmptySelection = true,
    this.showOptionalLabel = false,
  });

  final IconData icon;
  final String label;
  final List<T> values;
  final T? value;
  final String fieldName;
  final UpdateUserProfilePatch Function(T? value) patchForValue;
  final CatchContractFieldConstraints contract;
  final String Function(T value) contractValue;
  final String? emptyValueText;
  final bool allowEmptySelection;
  final bool showOptionalLabel;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onSaved;
  final VoidCallback onCancel;
  final ProfileFieldSaver saver;

  @override
  Widget build(BuildContext context) {
    return ProfileInlineSingleChoiceEntryEditor<T>(
      key: ValueKey('inline-$fieldName-entry-editor'),
      icon: icon,
      label: label,
      values: values,
      currentValue: value,
      emptyValueText: emptyValueText,
      allowEmptySelection: allowEmptySelection,
      showOptionalLabel: showOptionalLabel,
      fieldName: fieldName,
      contract: contract,
      contractValue: contractValue,
      patchForValue: patchForValue,
      saver: saver,
      isExpanded: isExpanded,
      isAddAffordance: value == null,
      onTap: onTap,
      onSaved: onSaved,
      onCancel: onCancel,
    );
  }
}

class ProfilePromptRow extends StatelessWidget {
  const ProfilePromptRow({
    super.key,
    required this.slot,
    required this.isExpanded,
    required this.onTap,
    required this.onSaved,
    required this.onCancel,
    required this.saver,
  });

  final SelfProfilePromptSlotState slot;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onSaved;
  final VoidCallback onCancel;
  final ProfileFieldSaver saver;

  @override
  Widget build(BuildContext context) {
    final text = slot.displayText;
    return ProfileInlinePromptEntryEditor(
      key: ValueKey('inline-${slot.fieldName}-entry-editor'),
      icon: CatchIcons.quote,
      currentAnswer: text,
      currentPromptId: slot.currentPromptId,
      promptIndex: slot.index,
      availablePromptIds: slot.availablePromptIds,
      fieldName: slot.fieldName,
      isExpanded: isExpanded,
      isAddAffordance: slot.isAddAffordance,
      onTap: onTap,
      onSaved: onSaved,
      onCancel: onCancel,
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
