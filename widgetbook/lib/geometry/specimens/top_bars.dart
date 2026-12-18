import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';

import '../../support/contract_preview.dart';
import '../../support/geometry_preview.dart';

@widgetbook.UseCase(
  name: 'Geometry matrix',
  type: CatchTopBar,
  path: '[Geometry system]',
)
Widget topBarGeometryMatrix(BuildContext context) {
  return widgetbookGeometryPage(
    context,
    title: 'Top bars',
    contractIds: const ['catch.top_bar'],
    principles: const [
      'The bar owns safe area, height, gutter, back, and action lanes.',
      'Compact tool and tab-home tops retain one alignment system.',
      'Wide windows draw every variant as one 56 px row.',
    ],
    children: [
      _topBarSpecimen(
        context,
        label: 'Compact tool',
        child: const CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Event details',
          back: CatchTopBarBack(onPressed: widgetbookNoop),
        ),
      ),
      _topBarSpecimen(
        context,
        label: 'Tab home',
        child: const CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          kicker: 'Review requests',
          title: 'Upcoming events',
        ),
      ),
      _topBarSpecimen(
        context,
        label: 'Identity and overflow',
        child: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'Chats',
          identity: const CatchTopBarIdentity(
            name: 'Taylor from Sunday Social',
            label: "View Taylor from Sunday Social's profile",
            onTap: widgetbookNoop,
          ),
          actions: [
            CatchActionMenu<String>(
              tooltip: 'Conversation actions',
              onSelected: widgetbookIgnoreString,
              items: const [
                CatchActionMenuItem(value: 'share', label: 'Share card'),
                CatchActionMenuItem(
                  value: 'block',
                  label: 'Block',
                  isDestructive: true,
                ),
              ],
            ),
          ],
        ),
      ),
      _topBarSpecimen(
        context,
        label: 'Expanded search',
        description:
            'On an expanded window the search field starts the actions.',
        width: WidgetbookShellLayout.desktop,
        sizeClass: CatchWindowSize.expanded,
        child: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'Explore',
          search: CatchTopBarSearch(
            copy: catchSearchFieldCopy(context.l10n),
            value: '',
            placeholder: 'Search events and organizers',
            tooltip: 'Search Explore',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
    ],
  );
}

Widget _topBarSpecimen(
  BuildContext context, {
  required String label,
  required Widget child,
  String? description,
  double width = widgetbookGeometryPhoneWidth,
  CatchWindowSize sizeClass = CatchWindowSize.compact,
}) {
  return widgetbookGeometrySpecimen(
    context,
    label: label,
    description: description,
    child: WidgetbookShellWindow(
      width: width,
      sizeClass: sizeClass,
      child: child,
    ),
  );
}
