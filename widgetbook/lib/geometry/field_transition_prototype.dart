import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/gallery_title.dart';

/// Interactive production transition reference.
///
/// This page intentionally owns no interaction painter or animation timeline.
/// Every frame comes from CatchField/CatchSection, so a regression here is the
/// same regression users receive in the app.
@widgetbook.UseCase(
  name: 'Production interaction transitions',
  type: CatchSection,
  path: '[Geometry system]',
)
Widget fieldTransitionPrototype(BuildContext context) {
  return const _ProductionInteractionTransitionPage();
}

class _ProductionInteractionTransitionPage extends StatefulWidget {
  const _ProductionInteractionTransitionPage();

  @override
  State<_ProductionInteractionTransitionPage> createState() =>
      _ProductionInteractionTransitionPageState();
}

class _ProductionInteractionTransitionPageState
    extends State<_ProductionInteractionTransitionPage> {
  bool _containedOpen = false;
  bool _dividedOpen = false;
  Set<String> _containedSelection = const {'Catch Hosts'};
  Set<String> _dividedSelection = const {'Two hours before'};

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: CatchPageBody.screen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Production field transitions',
              style: galleryTitleStyle(context),
            ),
            const SizedBox(height: CatchSpacing.s2),
            CatchText(
              'Press, hold, release, select, and close each real field. There is no prototype timeline: the two samples execute the production motion and geometry directly.',
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            const SizedBox(height: CatchSpacing.s6),
            CatchSectionList.responsive(
              emptyStateOmitted: true,
              mode: CatchSectionListMode.adaptiveTwoColumn,
              items: [
                CatchSectionListItem(
                  child: _labelledSection(
                    context,
                    title: 'Contained section',
                    description:
                        'One rounded section perimeter clips rectangular active bands.',
                    section: CatchSection(
                      title: 'Event settings',
                      children: [
                        CatchField<String>.control(
                          copy: catchFieldCopy(context.l10n),
                          title: 'Host',
                          icon: CatchIcons.host,
                          disclosureMode: _containedOpen
                              ? CatchFieldMode.controlledExpanded
                              : CatchFieldMode.controlledCollapsed,
                          onOpenChanged: (open) =>
                              setState(() => _containedOpen = open),
                          body: _containedSelection.isEmpty
                              ? null
                              : _containedSelection.join(' · '),
                          child: CatchChoiceInput<String>(
                            values: const [
                              'Catch Hosts',
                              'Sunday Social',
                              'Bandra Runs',
                            ],
                            itemLabelBuilder: _identity,
                            selected: _containedSelection,
                            mode: CatchChipMode.single,
                            autoClose: true,
                            onChanged: (selection) => setState(
                              () => _containedSelection = Set.unmodifiable(
                                selection,
                              ),
                            ),
                          ),
                        ),
                        CatchField.nav(
                          copy: catchFieldCopy(context.l10n),
                          title: 'Location',
                          body: 'Carter Road promenade',
                          icon: CatchIcons.location,
                          onTap: _noop,
                        ),
                      ],
                    ),
                  ),
                ),
                CatchSectionListItem(
                  lane: CatchSectionListPlacement.secondary,
                  child: _labelledSection(
                    context,
                    title: 'Divided section',
                    description:
                        'Compact pages use a full-bleed band; split panes automatically choose the bounded rounded tile.',
                    section: CatchSection(
                      title: 'Notifications',
                      children: [
                        CatchField<String>.control(
                          copy: catchFieldCopy(context.l10n),
                          title: 'Reminder timing',
                          icon: CatchIcons.time,
                          disclosureMode: _dividedOpen
                              ? CatchFieldMode.controlledExpanded
                              : CatchFieldMode.controlledCollapsed,
                          onOpenChanged: (open) =>
                              setState(() => _dividedOpen = open),
                          body: _dividedSelection.isEmpty
                              ? null
                              : _dividedSelection.join(' · '),
                          child: CatchChoiceInput<String>(
                            values: const [
                              'Two hours before',
                              'One day before',
                              'Off',
                            ],
                            itemLabelBuilder: _identity,
                            selected: _dividedSelection,
                            mode: CatchChipMode.single,
                            autoClose: true,
                            onChanged: (selection) => setState(
                              () => _dividedSelection = Set.unmodifiable(
                                selection,
                              ),
                            ),
                          ),
                        ),
                        CatchField.nav(
                          copy: catchFieldCopy(context.l10n),
                          title: 'Delivery',
                          body: 'Push and email',
                          icon: CatchIcons.notifications,
                          onTap: _noop,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _labelledSection(
  BuildContext context, {
  required String title,
  required String description,
  required Widget section,
}) {
  final t = CatchTokens.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CatchText(title, variant: CatchTextVariant.titleRow),
      const SizedBox(height: CatchSpacing.s1),
      Text(
        description,
        style: CatchTextStyles.supporting(context, color: t.ink2),
      ),
      const SizedBox(height: CatchSpacing.s3),
      section,
    ],
  );
}

String _identity(String value) => value;
void _noop() {}
