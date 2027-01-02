import 'package:catch_platform/routing/route_contract.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens the page a notification is about, and says whether it could.
///
/// Explore is a tab: it is gone to. Pushed over this page it would stack a
/// second frame of tabs on the first.
Future<bool> openNotificationRoute(BuildContext context, String route) async {
  try {
    if (Uri.parse(route).path == Routes.exploreScreen.path) {
      context.go(route);
    } else {
      await context.push(route);
    }
    return true;
  } on Object {
    return false;
  }
}
