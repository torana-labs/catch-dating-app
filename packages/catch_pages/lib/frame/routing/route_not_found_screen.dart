import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The page a link the route table does not know opens, in either app: it
/// says the page is not here and offers the app's home, rather than a blank
/// or a crash.
class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({super.key, required this.isHostApp});

  /// Whether home is the Host app's Today rather than the guest app's Home.
  final bool isHostApp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchScreen(
      body: CatchEmptyState(
        icon: CatchIcons.noResults,
        title: l10n.sharedRouteNotFoundTitle,
        message: l10n.sharedRouteNotFoundBody,
        actions: [
          CatchButton(
            label: l10n.sharedRouteNotFoundGoHome,
            onPressed: () => context.go(
              isHostApp
                  ? Routes.hostTodayScreen.path
                  : Routes.dashboardScreen.path,
            ),
          ),
        ],
      ),
    );
  }
}
