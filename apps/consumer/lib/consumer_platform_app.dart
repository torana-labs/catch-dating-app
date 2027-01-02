import 'package:catch_consumer_app/razorpay_checkout_adapter.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_payments/data/razorpay_checkout.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart' show CatchWorkspaceBackScope;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Consumer routing shell; entrypoints install native bindings at bootstrap.
class ConsumerPlatformApp extends StatelessWidget {
  const ConsumerPlatformApp({super.key});

  @override
  Widget build(BuildContext context) => CatchWorkspaceBackScope(
    // A page opened by a link or a push is alone: back leads home.
    onBack: () {
      final router = ProviderScope.containerOf(
        context,
      ).read(consumerGoRouterProvider);
      router.canPop() ? router.pop() : router.go(Routes.dashboardScreen.path);
    },
    child: AppRouterRoot(routerProvider: consumerGoRouterProvider),
  );
}

/// Production native bindings shared by supervised native entrypoints.
///
/// Keeping these bindings in one list prevents an acceptance harness from
/// substituting a fake checkout while leaving the shipped app unchanged.
List<Override> consumerPlatformOverrides() => [
  razorpayCheckoutFactoryProvider.overrideWith(_nativeCheckoutFactory),
];

// The keep-alive factory owns native exclusion across auth-scoped repository
// replacements. Each app root gets its own coordinator; no global test or
// account state is retained outside the app's provider container.
RazorpayCheckoutFactory _nativeCheckoutFactory(Ref ref) {
  final coordinator = RazorpayNativeCheckoutCoordinator();
  return () => PluginRazorpayCheckout(
    gateway: PluginRazorpayGateway(coordinator: coordinator),
  );
}
