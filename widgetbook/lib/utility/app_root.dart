import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_dating_app/pages/frame/app_router_root.dart';
import 'package:catch_dating_app/pages/frame/routing/router_frame.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';
import '../support/widgetbook_harness.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Root shell',
  type: AppRouterRoot,
  path: '[P3 utility surfaces]/App root',
)
Widget appRouterRootState(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'AppRouterRoot',
    contractId: 'app.root',
    children: [
      WidgetbookPageStateCard(
        label: 'router shell with force-update pass-through',
        child: WidgetbookUtilityDeviceFrame(child: _AppRouterRootScope()),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Loading route',
  type: RouteLoadingScreen,
  path: '[P3 utility surfaces]/App root',
)
Widget routeLoadingScreenState(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'RouteLoadingScreen',
    contractId: 'app.route_loading',
    children: [
      for (final (label, isHostApp) in const [
        ('guest app, waiting on sign-in', false),
        ('Host app', true),
      ])
        WidgetbookPageStateCard(
          label: label,
          child: WidgetbookUtilityDeviceFrame(
            child: WidgetbookFixtureScope(
              overrides: [
                uidProvider.overrideWithValue(const AsyncLoading<String?>()),
              ],
              child: RouteLoadingScreen(isHostApp: isHostApp),
            ),
          ),
        ),
    ],
  );
}

class _AppRouterRootScope extends StatefulWidget {
  const _AppRouterRootScope();

  @override
  State<_AppRouterRootScope> createState() => _AppRouterRootScopeState();
}

class _AppRouterRootScopeState extends State<_AppRouterRootScope> {
  late final GoRouter _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Center(
            child: Text(
              'Widgetbook app root',
              style: CatchTextStyles.titleL(context),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WidgetbookFixtureScope(
      overrides: [
        consumerGoRouterProvider.overrideWithValue(_router),
        forceUpdateRequiredProvider.overrideWithValue(
          const AsyncData<bool>(false),
        ),
        watchUserProfileProvider.overrideWith(
          (ref) => Stream<UserProfile?>.value(null),
        ),
      ],
      child: AppRouterRoot(routerProvider: consumerGoRouterProvider),
    );
  }
}
