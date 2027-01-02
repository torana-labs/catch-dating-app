import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/self_profile_photo_intent_factory.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/widgets/profile_answer_visibility_section.dart';
import 'package:catch_consumer_app/profile/widgets/profile_prompt_section.dart';
import 'package:catch_consumer_app/profile/widgets/profile_saved_field.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/labelled.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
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
  /// How many prompts there were when one more was asked for. It stands open
  /// until the profile has it.
  int? _addingTo;

  @override
  Widget build(BuildContext context) => CatchFormScope(
    limits: _limits,
    child: CatchDataBody<UserProfile>(
      lane: CatchPageBodySize.reading,
      data: widget.data,
      sample: sampleSelfProfile,
      sectionsBuilder: (user) {
        final l10n = context.l10n;
        final editState = SelfProfileEditTabState.fromProfile(
          user: user,
          uploadState: widget.uploadState,
        );
        const photoActions = SelfProfilePhotoIntentFactory();
        final save = widget.saver.saveFields;
        final answered = editState.completedPromptCount;
        final adding =
            (_addingTo == answered || answered == 0) &&
            answered < maxProfilePromptAnswers;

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
            title: l10n.userProfileProfileTabTitlePrompts,
            note: l10n
                .userProfileProfileTabVisiblecopyCompletedpromptcountOfMaxprofilepromptanswersAnswered(
                  completedPromptCount: answered,
                  maxProfilePromptAnswers: maxProfilePromptAnswers,
                ),
            action: adding || answered == maxProfilePromptAnswers
                ? null
                : CatchSectionAction(
                    label: l10n.profilePromptAdd,
                    onPressed: () => setState(() => _addingTo = answered),
                  ),
            dividers: CatchSectionPlacement.none,
            children: [
              CatchStack(
                children: [
                  for (final slot in editState.promptSlots.take(
                    answered + (adding ? 1 : 0),
                  ))
                    ProfilePromptSection(
                      key: ValueKey('profile-prompt-${slot.index}'),
                      slot: slot,
                      saver: widget.saver,
                    ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: l10n.userProfileProfileTabTitleAboutYou,
            children: [
              ProfileSavedField<String>(
                key: const ValueKey('profile-displayName'),
                value: user.publicDisplayName,
                clean: (typed) => typed.trim(),
                problem: validateRequiredDisplayName,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(displayName: value)),
                builder: (_, saved) => CatchTextField(
                  field: _ProfileField.displayName,
                  label:
                      l10n.userProfileSelfProfileEditTabStateLabelDisplayName,
                  mode: CatchTextFieldMode.name,
                  value: saved.value,
                  error: saved.problem,
                  status: saved.status,
                  onChanged: saved.type,
                ),
              ),
              ProfileSavedField<String>(
                key: const ValueKey('profile-email'),
                value: user.email,
                clean: (typed) => typed.trim(),
                problem: validateOptionalEmail,
                onSave: (value) => save(UpdateUserProfilePatch(email: value)),
                builder: (_, saved) => CatchTextField(
                  field: _ProfileField.email,
                  label: l10n.userProfileSelfProfileEditTabStateLabelEmail,
                  mode: CatchTextFieldMode.email,
                  value: saved.value,
                  error: saved.problem,
                  status: saved.status,
                  onChanged: saved.type,
                ),
              ),
              ProfileSavedField<String>(
                key: const ValueKey('profile-instagramHandle'),
                value: user.instagramHandle ?? '',
                clean: normalizeInstagramHandle,
                problem: validateOptionalInstagramHandle,
                onSave: (value) => save(
                  UpdateUserProfilePatch(
                    instagramHandle: value.isEmpty ? null : value,
                  ),
                ),
                builder: (_, saved) => CatchTextField(
                  field: _ProfileField.instagram,
                  label: l10n.userProfileSelfProfileEditTabStateLabelInstagram,
                  mode: CatchTextFieldMode.handle,
                  value: saved.value,
                  error: saved.problem,
                  status: saved.status,
                  onChanged: saved.type,
                ),
              ),
              ProfileSavedField<int?>(
                key: const ValueKey('profile-height'),
                value: user.height,
                onSave: (value) => save(UpdateUserProfilePatch(height: value)),
                builder: (_, saved) => CatchChoiceField<int>(
                  label: l10n.userProfileSelfProfileEditTabStateLabelHeight,
                  optional: true,
                  ordered: true,
                  opensOn: defaultHeightCm,
                  value: saved.value,
                  options: [
                    for (var cm = minimumHeightCm; cm <= maximumHeightCm; cm++)
                      CatchSelectionMenuItem(
                        value: cm,
                        label: l10n.userProfileInlineEditorHeightBodyHeightcmCm(
                          heightCm: cm,
                        ),
                      ),
                  ],
                  onChanged: saved.pick,
                ),
              ),
              ProfileSavedField<String?>(
                key: const ValueKey('profile-city'),
                value: cityOptionByName(user.city)?.effectiveMarketId,
                onSave: (value) => save(UpdateUserProfilePatch(city: value)),
                builder: (_, saved) => CatchChoiceField<String>(
                  label: l10n.userProfileSelfProfileEditTabStateLabelCity,
                  optional: true,
                  value: saved.value,
                  options: [
                    for (final city in defaultCityOptions)
                      // Setup also takes a city that is still to open.
                      if (city.profileSelectable ||
                          city.effectiveMarketId == saved.value)
                        CatchSelectionMenuItem(
                          value: city.effectiveMarketId,
                          label: city.label,
                        ),
                  ],
                  onChanged: saved.pick,
                ),
              ),
              ProfileSavedField<String>(
                key: const ValueKey('profile-occupation'),
                value: user.occupation ?? '',
                clean: (typed) => typed.trim(),
                problem: (value) => validateOptionalProfileShortText(
                  value,
                  label: l10n.userProfileSelfProfileEditTabStateLabelJobTitle,
                ),
                onSave: (value) => save(
                  UpdateUserProfilePatch(
                    occupation: value.isEmpty ? null : value,
                  ),
                ),
                builder: (_, saved) => CatchTextField(
                  field: _ProfileField.occupation,
                  label: l10n.userProfileSelfProfileEditTabStateLabelJobTitle,
                  value: saved.value,
                  error: saved.problem,
                  status: saved.status,
                  onChanged: saved.type,
                ),
              ),
              ProfileSavedField<String>(
                key: const ValueKey('profile-company'),
                value: user.company ?? '',
                clean: (typed) => typed.trim(),
                problem: (value) => validateOptionalProfileShortText(
                  value,
                  label: l10n.userProfileSelfProfileEditTabStateLabelCompany,
                ),
                onSave: (value) => save(
                  UpdateUserProfilePatch(company: value.isEmpty ? null : value),
                ),
                builder: (_, saved) => CatchTextField(
                  field: _ProfileField.company,
                  label: l10n.userProfileSelfProfileEditTabStateLabelCompany,
                  value: saved.value,
                  error: saved.problem,
                  status: saved.status,
                  onChanged: saved.type,
                ),
              ),
              ProfileChoiceField<EducationLevel>(
                key: const ValueKey('profile-education'),
                label: l10n.userProfileSelfProfileEditTabStateLabelEducation,
                value: user.education,
                values: EducationLevel.values,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(education: value)),
              ),
              ProfileChoiceField<Religion>(
                key: const ValueKey('profile-religion'),
                label: l10n.userProfileSelfProfileEditTabStateLabelReligion,
                value: user.religion,
                values: Religion.values,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(religion: value)),
              ),
              ProfileSavedField<List<Language>>(
                key: const ValueKey('profile-languages'),
                value: user.languages,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(languages: value)),
                builder: (_, saved) => CatchMultiChoiceField<Language>(
                  label: l10n.userProfileSelfProfileEditTabStateLabelLanguages,
                  optional: true,
                  values: saved.value.toSet(),
                  options: [
                    for (final language in Language.values)
                      CatchSelectionMenuItem(
                        value: language,
                        label: language.label,
                      ),
                  ],
                  onChanged: (values) => saved.pick([...values]),
                ),
              ),
              ProfileChoiceField<RelationshipGoal>(
                key: const ValueKey('profile-relationshipGoal'),
                label: l10n.userProfileSelfProfileEditTabStateLabelLookingFor,
                placeholder: l10n.userProfileSelfProfileEditEmptyLookingFor,
                value: user.relationshipGoal,
                values: RelationshipGoal.values,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(relationshipGoal: value)),
              ),
            ],
          ),
          // Fixed once the account is made.
          CatchSection(
            children: [
              if (user.dateOfBirth case final birthday?)
                CatchFactRow(
                  label:
                      l10n.userProfileSelfProfileEditTabStateLabelDateOfBirth,
                  value: l10n.profileEditBirthdayAndAge(
                    date: AppTimeFormatters.monthDayYear(birthday),
                    age: user.ageOn(DateTime.now())!,
                  ),
                ),
              if (user.gender case final gender?)
                CatchFactRow(
                  label: l10n.userProfileSelfProfileEditTabStateLabelGender,
                  value: gender.label,
                ),
            ],
          ),
          CatchSection(
            title: l10n.userProfileProfileTabTitleLifestyle,
            children: [
              ProfileChoiceField<DrinkingHabit>(
                key: const ValueKey('profile-drinking'),
                label: l10n.userProfileSelfProfileEditTabStateLabelDrinking,
                placeholder: l10n.userProfileSelfProfileEditEmptyDrinking,
                value: user.drinking,
                values: DrinkingHabit.values,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(drinking: value)),
              ),
              ProfileChoiceField<SmokingHabit>(
                key: const ValueKey('profile-smoking'),
                label: l10n.userProfileSelfProfileEditTabStateLabelSmoking,
                placeholder: l10n.userProfileSelfProfileEditEmptySmoking,
                value: user.smoking,
                values: SmokingHabit.values,
                onSave: (value) => save(UpdateUserProfilePatch(smoking: value)),
              ),
              ProfileChoiceField<WorkoutFrequency>(
                key: const ValueKey('profile-workout'),
                label: l10n.userProfileSelfProfileEditTabStateLabelWorkout,
                placeholder: l10n.userProfileSelfProfileEditEmptyWorkout,
                value: user.workout,
                values: WorkoutFrequency.values,
                onSave: (value) => save(UpdateUserProfilePatch(workout: value)),
              ),
              ProfileChoiceField<DietaryPreference>(
                key: const ValueKey('profile-diet'),
                label: l10n.userProfileSelfProfileEditTabStateLabelDiet,
                placeholder: l10n.userProfileSelfProfileEditEmptyDiet,
                value: user.diet,
                values: DietaryPreference.values,
                onSave: (value) => save(UpdateUserProfilePatch(diet: value)),
              ),
              ProfileChoiceField<ChildrenStatus>(
                key: const ValueKey('profile-children'),
                label: l10n.userProfileSelfProfileEditTabStateLabelChildren,
                placeholder: l10n.userProfileSelfProfileEditEmptyChildren,
                value: user.children,
                values: ChildrenStatus.values,
                onSave: (value) =>
                    save(UpdateUserProfilePatch(children: value)),
              ),
            ],
          ),
          // Who sees the answers above, on the same screen as the answers.
          ProfileAnswerVisibilitySection(user: user, saver: widget.saver),
        ];
      },
    ),
  );
}

enum _ProfileField { displayName, email, instagram, occupation, company }

// Nothing here has to be filled in, so no field says it is optional.
final _limits = <Object, CatchFieldLimits>{
  _ProfileField.displayName: CatchContractConstraints
      .updateUserProfilePatchDisplayName
      .limits
      .whenGiven,
  _ProfileField.email:
      CatchContractConstraints.updateUserProfilePatchEmail.limits,
  _ProfileField.instagram:
      CatchContractConstraints.updateUserProfilePatchInstagramHandle.limits,
  _ProfileField.occupation:
      CatchContractConstraints.updateUserProfilePatchOccupation.limits,
  _ProfileField.company:
      CatchContractConstraints.updateUserProfilePatchCompany.limits,
};

/// One of the profile's fixed answers, or none.
class ProfileChoiceField<T extends Labelled> extends StatelessWidget
    with CatchOutlinedField {
  const ProfileChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.values,
    required this.onSave,
    this.placeholder,
  });

  final String label;
  final T? value;
  final List<T> values;
  final Future<void> Function(T? value) onSave;

  /// The question in the empty box, such as "Do you smoke?".
  final String? placeholder;

  @override
  Widget build(BuildContext context) => ProfileSavedField<T?>(
    value: value,
    onSave: onSave,
    builder: (_, saved) => CatchChoiceField<T>(
      label: label,
      placeholder: placeholder,
      optional: true,
      value: saved.value,
      options: [
        for (final value in values)
          CatchSelectionMenuItem(value: value, label: value.label),
      ],
      onChanged: saved.pick,
    ),
  );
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
