import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/geometry_preview.dart';
import '../../support/widgetbook_frame.dart';

@widgetbook.UseCase(
  name: 'Responsive page contexts',
  type: CatchSection,
  path: '[Geometry system]',
)
Widget responsivePageContextMatrix(BuildContext context) {
  return widgetbookGeometryPage(
    context,
    title: 'Responsive page contexts',
    contractIds: const [
      'catch.screen_body',
      'catch.stack',
      'catch.section',
      'catch.top_bar',
      'catch.tab_bar',
    ],
    principles: const [
      'The shell chooses bottom, rail, or sidebar navigation from the full viewport width.',
      'The page chooses centered or multi-column composition from its remaining local width.',
      'Whole sections move between columns; field geometry remains unchanged.',
      'Split-screen widths return to one column without a tablet-only override.',
    ],
    children: [
      _keyboardFocusTreatmentStudy(context),
      _responsivePageContextSpecimen(
        context,
        label: 'Compact phone · centered single column',
        description:
            '390 × 640. A floating bottom bar publishes its obstruction while the form remains one readable column.',
        viewportWidth: _compactPhoneViewportWidth,
        viewportHeight: _compactViewportHeight,
        platform: TargetPlatform.iOS,
        twoColumns: false,
      ),
      _responsivePageContextSpecimen(
        context,
        label: 'Tablet portrait · centered single column',
        description:
            '720 × 640. The shell moves navigation to a rail; the settings form stays centered and capped at the production content width.',
        viewportWidth: _tabletPortraitViewportWidth,
        viewportHeight: _compactViewportHeight,
        platform: TargetPlatform.android,
        twoColumns: false,
      ),
      _responsivePageContextSpecimen(
        context,
        label: 'Tablet workspace · explicit two-column sections',
        description:
            '820 × 660. Independent sections may form two columns, but no individual field section is split.',
        viewportWidth: _tabletWorkspaceViewportWidth,
        viewportHeight: _tabletViewportHeight,
        platform: TargetPlatform.android,
        twoColumns: true,
      ),
      _responsivePageContextSpecimen(
        context,
        label: 'Expanded viewport · sidebar and two-column sections',
        description:
            '1180 × 700. The shell owns the wider sidebar while the page lays out two bounded section columns in the remaining space.',
        viewportWidth: _expandedViewportWidth,
        viewportHeight: _expandedViewportHeight,
        platform: TargetPlatform.android,
        twoColumns: true,
      ),
      _responsivePageContextSpecimen(
        context,
        label: 'Narrow split screen · automatic one-column fallback',
        description:
            '540 × 640. The same two-column page intent collapses at compact local width and returns navigation to the bottom edge.',
        viewportWidth: _splitScreenViewportWidth,
        viewportHeight: _compactViewportHeight,
        platform: TargetPlatform.iOS,
        twoColumns: true,
      ),
    ],
  );
}

Widget _keyboardFocusTreatmentStudy(BuildContext context) {
  return widgetbookGeometrySpecimen(
    context,
    label: 'Confirmed · full-bleed keyboard focus indicator',
    description:
        'Press Tab until Reminder timing is focused. The production field keeps the accepted full-bleed tint and adds a 2 px inset perimeter inside the interaction-plane edge.',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final comparisonWidth = constraints.maxWidth
            .clamp(0, widgetbookGeometryComponentWidth)
            .toDouble();
        return _keyboardFocusTreatmentSample(
          context,
          width: comparisonWidth,
          label: 'Inset perimeter',
          description:
              'The full interaction plane owns one continuous focus ring; the row does not add a second local outline.',
        );
      },
    ),
  );
}

Widget _keyboardFocusTreatmentSample(
  BuildContext context, {
  required double width,
  required String label,
  required String description,
}) {
  return widgetbookGeometrySectionHeaderComparison(
    context,
    width: width,
    label: label,
    description: description,
    child: WidgetbookFrame(
      padding: CatchSurfacePadding.none,
      clip: true,
      child: CatchPageBody.screen(
        children: [
          CatchSection(
            title: 'Notifications',
            children: [
              CatchLinkRow(
                title: 'Reminder timing',
                value: 'Two hours before',
                onTap: widgetbookNoop,
              ),
              CatchLinkRow(
                title: 'Delivery',
                value: 'Push and email',
                onTap: widgetbookNoop,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _responsivePageContextSpecimen(
  BuildContext context, {
  required String label,
  required String description,
  required double viewportWidth,
  required double viewportHeight,
  required TargetPlatform platform,
  required bool twoColumns,
}) {
  return widgetbookGeometrySpecimen(
    context,
    label: label,
    description: description,
    child: _scaledReviewViewport(
      context,
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(viewportWidth, viewportHeight),
            padding: platform == TargetPlatform.iOS
                ? const EdgeInsets.only(bottom: CatchSpacing.s5)
                : EdgeInsets.zero,
            viewPadding: platform == TargetPlatform.iOS
                ? const EdgeInsets.only(bottom: CatchSpacing.s5)
                : EdgeInsets.zero,
            viewInsets: EdgeInsets.zero,
          ),
          child: _responsiveGeometryShell(
            context,
            viewportWidth: viewportWidth,
            twoColumns: twoColumns,
          ),
        ),
      ),
    ),
  );
}

Widget _scaledReviewViewport(
  BuildContext context, {
  required double viewportWidth,
  required double viewportHeight,
  required Widget child,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final scale = constraints.maxWidth < viewportWidth
          ? constraints.maxWidth / viewportWidth
          : 1.0;
      return SizedBox(
        width: double.infinity,
        height: viewportHeight * scale,
        child: FittedBox(
          fit: BoxFit.contain,
          alignment: AlignmentDirectional.topCenter,
          child: SizedBox(
            width: viewportWidth,
            height: viewportHeight,
            child: WidgetbookFrame(
              padding: CatchSurfacePadding.none,
              clip: true,
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

Widget _responsiveGeometryShell(
  BuildContext context, {
  required double viewportWidth,
  required bool twoColumns,
}) {
  return CatchAppShell(
    // Nothing above the specimen is a CatchRoot, so the auto layout would
    // read compact at every width: place the bar from the viewport, as the
    // apps place theirs from the window.
    navigation: CatchTabBar<int>(
      items: _responsiveNavigationItems,
      active: 1,
      onChanged: _ignoreInt,
      layout: switch (CatchWindowSize.fromWidth(viewportWidth)) {
        CatchWindowSize.compact => CatchTabBarPlacement.bottom,
        CatchWindowSize.medium => CatchTabBarPlacement.rail,
        CatchWindowSize.expanded => CatchTabBarPlacement.sidebar,
      },
    ),
    child: CatchScreen(
      topBar: const CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'Event settings',
      ),
      body: CatchPageBody.sections(
        [
          _responsiveEventSettingsSection(context),
          if (!twoColumns) _responsiveNotificationSection(context),
          _responsivePrivacySection(context),
        ],
        aside: [if (twoColumns) _responsiveNotificationSection(context)],
        lane: twoColumns ? CatchPageBodySize.full : CatchPageBodySize.reading,
      ),
    ),
  );
}

Widget _responsiveEventSettingsSection(BuildContext context) {
  return CatchSection(
    title: 'Event settings',
    children: [
      CatchLinkRow(title: 'Host', value: 'Catch Hosts', onTap: widgetbookNoop),
      CatchLinkRow(
        title: 'Location',
        value: 'Carter Road promenade',
        onTap: widgetbookNoop,
      ),
    ],
  );
}

Widget _responsiveNotificationSection(BuildContext context) {
  return CatchSection(
    title: 'Notifications',
    children: [
      CatchSettingRow(
        title: 'Allow reminders',
        support: 'Push and email',
        value: true,
        onChanged: widgetbookGeometryIgnoreBool,
      ),
      CatchLinkRow(
        title: 'Reminder timing',
        value: 'Two hours before',
        onTap: widgetbookNoop,
      ),
    ],
  );
}

Widget _responsivePrivacySection(BuildContext context) {
  return CatchSection(
    title: 'Guest visibility',
    children: [
      CatchSettingRow(
        title: 'Show guest list',
        support: 'Visible after joining',
        value: true,
        onChanged: widgetbookGeometryIgnoreBool,
      ),
      CatchLinkRow(
        title: 'Contact policy',
        value: 'Hosts only',
        onTap: widgetbookNoop,
      ),
    ],
  );
}

const _compactPhoneViewportWidth = 390.0;

const _splitScreenViewportWidth = 540.0;

const _tabletPortraitViewportWidth = 720.0;

const _tabletWorkspaceViewportWidth = 820.0;

const _expandedViewportWidth = 1180.0;

const _compactViewportHeight = 640.0;

const _tabletViewportHeight = 660.0;

const _expandedViewportHeight = 700.0;

final _responsiveNavigationItems = <CatchTabBarItem<int>>[
  CatchTabBarItem(id: 0, icon: CatchIcons.home, label: 'Home'),
  CatchTabBarItem(id: 1, icon: CatchIcons.settings, label: 'Settings'),
  CatchTabBarItem(id: 2, icon: CatchIcons.chat, label: 'Chats', badgeCount: 3),
  CatchTabBarItem(id: 3, icon: CatchIcons.person, label: 'You'),
];

void _ignoreInt(int _) {}
