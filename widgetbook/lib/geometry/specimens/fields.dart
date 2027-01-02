import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/geometry_preview.dart';

/// Cross-family comparison pages for reasoning about Catch component geometry.
///
/// The exhaustive state inventory remains on each component's "Contract
/// states" page. These pages deliberately compare only the states that reveal
/// shared silhouette, edge, spacing, alignment, plane, and viewport rules.

@widgetbook.UseCase(
  name: 'Geometry matrix',
  type: CatchSection,
  path: '[Geometry system]',
)
Widget fieldAndSectionGeometryMatrix(BuildContext context) {
  return widgetbookGeometryPage(
    context,
    title: 'Fields and sections',
    contractIds: const ['catch.field', 'catch.section'],
    principles: const [
      'The outermost containing primitive owns the perimeter.',
      'Sibling rows share internal hairlines instead of stacked borders.',
      'Internal field-group headers own a padded section rule inside the perimeter.',
      'Sections choose interaction policy: full bleed for compact divided groups, rounded tiles when explicitly requested, and rectangular bands inside a section-owned clip.',
    ],
    children: [
      widgetbookGeometrySpecimen(
        context,
        label: 'Standalone fields',
        description:
            'Standalone rows keep their own field geometry when no section supplies a perimeter.',
        child: SizedBox(
          width: widgetbookGeometryComponentWidth,
          child: Column(
            children: [
              CatchFactRow(label: 'Host', value: 'Catch Hosts'),
              CatchTextField(
                label: 'Public name',
                value: 'Harbour Line Social Run',
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
      widgetbookGeometrySpecimen(
        context,
        label: 'Contained field rows · internal header',
        description:
            'The header belongs to the bounded group and owns the same padded section rule as an uncontained field section.',
        child: SizedBox(
          width: widgetbookGeometryComponentWidth,
          child: CatchSection(
            title: 'Event settings',
            children: [
              CatchFactRow(label: 'Host', value: 'Catch Hosts'),
              CatchLinkRow(
                title: 'Location',
                value: 'Carter Road promenade',
                onTap: widgetbookNoop,
              ),
              CatchSettingRow(
                title: 'Allow reminders',
                support: 'Push and email',
                value: true,
                onChanged: widgetbookGeometryIgnoreBool,
              ),
            ],
          ),
        ),
      ),
      widgetbookGeometrySpecimen(
        context,
        label: 'Section variants · semantic ownership',
        description:
            'The content is identical, but the semantic owner differs. Page-subject groups stay divided; one bounded object uses a contained perimeter; plain remains reserved for a plane already owned by its parent.',
        child: LayoutBuilder(
          builder: (context, constraints) {
            final comparisonWidth = constraints.maxWidth >= 720
                ? (constraints.maxWidth - CatchSpacing.s4) / 2
                : constraints.maxWidth
                      .clamp(0, widgetbookGeometryComponentWidth)
                      .toDouble();
            return Wrap(
              spacing: CatchSpacing.s4,
              runSpacing: CatchSpacing.s5,
              children: [
                widgetbookGeometrySectionHeaderComparison(
                  context,
                  width: comparisonWidth,
                  label: 'Divided · page group',
                  description:
                      'Recommended default: type and hairlines provide hierarchy without adding another object.',
                  child: CatchSection(
                    title: 'Event settings',
                    children: _eventSettingRows(context),
                  ),
                ),
                widgetbookGeometrySectionHeaderComparison(
                  context,
                  width: comparisonWidth,
                  label: 'Contained · bounded object',
                  description:
                      'Use when the fields are perceived and acted on as one discrete object.',
                  child: CatchSection(
                    title: 'Event settings',
                    children: _eventSettingRows(context),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

List<Widget> _eventSettingRows(BuildContext context) => [
  CatchLinkRow(title: 'Host', support: 'Catch Hosts', onTap: widgetbookNoop),
  CatchLinkRow(
    title: 'Location',
    value: 'Carter Road promenade',
    onTap: widgetbookNoop,
  ),
  CatchSettingRow(
    title: 'Allow reminders',
    support: 'Push and email',
    value: true,
    onChanged: widgetbookGeometryIgnoreBool,
  ),
];
