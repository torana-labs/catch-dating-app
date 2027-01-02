import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Canonical single-choice chip states',
  type: CatchChip,
  path: '[P1 product surfaces]/Profiles/Inline Editors',
)
Widget profileSingleChipValueStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'CatchChip',
    contractId: 'catch.chip.choice.single',
    children: [
      WidgetbookProfileStateCard(
        label: 'selected',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileCompactPreviewHeight,
          child: Center(
            child: CatchChip.selectable(
              label: RelationshipGoal.relationship.label,
              selected: true,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'unselected',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileCompactPreviewHeight,
          child: Center(
            child: CatchChip.selectable(
              label: RelationshipGoal.friendship.label,
              selected: false,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'selected disabled',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileCompactPreviewHeight,
          child: Center(
            child: CatchChip.selectable(
              label: RelationshipGoal.relationship.label,
              selected: true,
              onChanged: null,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Canonical wrapping choice control states',
  type: CatchChoiceInput,
  path: '[P1 product surfaces]/Profiles/Inline Editors',
)
Widget profileMultiChipValueStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'CatchChoiceInput',
    contractId: 'catch.chip.field.multi',
    children: [
      WidgetbookProfileStateCard(
        label: 'selected and unselected wrap',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileInlinePreviewHeight,
          child: Padding(
            padding: CatchInsets.content,
            child: CatchChoiceInput<Language>(
              values: const [
                Language.english,
                Language.hindi,
                Language.marathi,
                Language.tamil,
                Language.gujarati,
              ],
              selected: const {Language.english, Language.hindi},
              itemLabelBuilder: (value) => value.label,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'disabled wrap',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileInlinePreviewHeight,
          child: Padding(
            padding: CatchInsets.content,
            child: CatchChoiceInput<Language>(
              values: const [
                Language.english,
                Language.hindi,
                Language.marathi,
                Language.tamil,
                Language.gujarati,
              ],
              selected: const {Language.english, Language.hindi},
              itemLabelBuilder: (value) => value.label,
              onChanged: null,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Canonical choice option states',
  type: CatchChoiceInput,
  path: '[P1 product surfaces]/Profiles/Inline Editors',
)
Widget profileChipOptionsStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'CatchChoiceInput options',
    contractId: 'catch.chip.field.options',
    children: [
      WidgetbookProfileStateCard(
        label: 'enabled selected',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.compactPanelHeight,
          child: Padding(
            padding: CatchInsets.content,
            child: CatchChoiceInput<Language>(
              values: const [
                Language.english,
                Language.hindi,
                Language.marathi,
              ],
              selected: const {Language.english},
              itemLabelBuilder: (value) => value.label,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'disabled',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.compactPanelHeight,
          child: Padding(
            padding: CatchInsets.content,
            child: CatchChoiceInput<Language>(
              values: const [
                Language.english,
                Language.hindi,
                Language.marathi,
              ],
              selected: const {Language.english, Language.hindi},
              itemLabelBuilder: (value) => value.label,
              onChanged: null,
            ),
          ),
        ),
      ),
    ],
  );
}
