import 'package:catch_dating_app/pages/frame/routing/route_not_found_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'preview.dart';

@widgetbook.UseCase(
  name: 'Unknown link',
  type: RouteNotFoundScreen,
  path: '[P3 utility surfaces]/Route not found',
)
Widget routeNotFoundScreenUnknownLink(BuildContext context) =>
    const WidgetbookUtilityDeviceFrame(
      child: RouteNotFoundScreen(isHostApp: false),
    );
