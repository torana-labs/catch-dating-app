import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/widgets/profile_answer_visibility_section.dart';
import 'package:catch_consumer_app/profile/widgets/profile_prompt_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'fixtures.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Field row section states',
  type: CatchSection,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileFieldRowSectionStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'CatchSection',
    contractId: 'screen.profile.edit_tab.field_row_section',
    children: [
      WidgetbookProfileStateCard(
        label: 'running section',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileMediaPreviewHeight,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              CatchSection(
                title: 'Running',
                children: [
                  CatchLinkRow(
                    title: 'Pace range',
                    value: '9:00-9:00/km',
                    onTap: null,
                  ),
                  CatchLinkRow(
                    title: 'Preferred distances',
                    value: '5 km, 10 km, 21 km',
                    onTap: null,
                  ),
                  CatchLinkRow(
                    title: 'Why I event',
                    value: 'Weight loss',
                    onTap: null,
                  ),
                  CatchLinkRow(
                    title: 'Favorite event times',
                    value: 'Early morning, Morning',
                    onTap: null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'count and first section',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileStandardPreviewHeight,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              CatchSection(
                title: 'Prompts',
                note: '3 of 3 answered',
                children: [
                  CatchLinkRow(
                    title: 'A perfect event with me looks like...',
                    value: 'Catch me if you can',
                    onTap: null,
                  ),
                  CatchLinkRow(
                    title: 'After an event, you can usually find me...',
                    value: 'ABCD',
                    onTap: null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'footer slot',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileStandardPreviewHeight,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              CatchSection(
                title: 'Privacy & safety',
                footer: const Text(
                  'Footer content stays below the field-row section.',
                ),
                children: [
                  CatchFactRow(label: 'Blocked users', value: '0'),
                  CatchFactRow(
                    label: 'Who can see you',
                    value: 'Runners on my events',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Question over its answer',
  type: ProfilePromptSection,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profilePromptEntryStates(BuildContext context) {
  final editState = SelfProfileEditTabState.fromProfile(
    user: widgetbookProfileViewer,
    uploadState: widgetbookProfileIdlePhotoUploadState,
  );
  final slot = editState.promptSlots.first;

  return WidgetbookProfileProfileCatalog(
    title: 'ProfilePromptSection',
    contractId: 'screen.profile.edit_tab.prompt_entry',
    children: [
      WidgetbookProfileStateCard(
        label: 'question and answer',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.activityArtHeight,
          child: ProfilePromptSection(
            slot: slot,
            saver: widgetbookProfileFieldSaver,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Profile answers guests see',
  type: ProfileAnswerVisibilitySection,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileAnswerVisibilitySectionStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'ProfileAnswerVisibilitySection',
    contractId: 'screen.profile.edit_tab.answer_visibility',
    children: [
      for (final (label, user) in [
        ('defaults: religion hidden', widgetbookProfileViewer),
        (
          'everything hidden',
          widgetbookProfileViewer.copyWith(
            prefsHideReligion: true,
            prefsHideRelationshipGoal: true,
            prefsHideDrinking: true,
            prefsHideSmoking: true,
            prefsHideChildren: true,
          ),
        ),
      ])
        WidgetbookProfileStateCard(
          label: label,
          child: ProfileAnswerVisibilitySection(
            user: user,
            saver: widgetbookProfileFieldSaver,
          ),
        ),
    ],
  );
}
