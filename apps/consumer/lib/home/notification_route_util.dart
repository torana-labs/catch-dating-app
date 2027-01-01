import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens the page a notification is about, and says whether it could.
Future<bool> openNotificationRoute(BuildContext context, String route) async {
  try {
    await context.push(route);
    return true;
  } on Object {
    return false;
  }
}
