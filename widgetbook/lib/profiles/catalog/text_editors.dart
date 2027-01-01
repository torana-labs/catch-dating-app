import 'package:catch_consumer_app/profile/widgets/profile_inline_editors.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'fixtures.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Inline prompt editor states',
  type: ProfileInlinePromptEntryEditor,
  path: '[P1 product surfaces]/Profiles/Inline Editors',
)
Widget profileInlinePromptEntryEditorStates(BuildContext context) {
  final prompt = widgetbookProfileViewer.profilePrompts.first;
  Widget promptEditor({required bool isNew}) {
    return ProfileInlinePromptEntryEditor(
      saver: widgetbookProfileFieldSaver,
      currentAnswer: isNew ? '' : prompt.answer,
      currentPromptId: isNew ? null : prompt.promptId,
      isAddAffordance: isNew,
      promptIndex: 0,
      availablePromptIds: profilePromptCatalog
          .map((definition) => definition.id)
          .take(5)
          .toList(growable: false),
      fieldName: 'profilePrompt:0',
      isExpanded: isNew,
      onTap: () {},
      onSaved: () {},
    );
  }

  return WidgetbookProfileProfileCatalog(
    title: 'ProfileInlinePromptEntryEditor',
    contractId: 'screen.profile.inline.prompt_entry',
    children: [
      WidgetbookProfileStateCard(
        label: 'question and answer',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileInlinePreviewHeight,
          child: promptEditor(isNew: false),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'new prompt',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileInlinePreviewHeight,
          child: promptEditor(isNew: true),
        ),
      ),
    ],
  );
}
