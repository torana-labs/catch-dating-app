import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The register Host speaks in: Host is a working tool, so its headings and
/// numbers take the platform font. The brand font stays on brand moments and
/// previews of what guests see, each of which puts itself back in
/// [CatchRegister.app].
const CatchRegister hostRegister = CatchRegister.quiet;

/// Host-owned app root selecting only the Host router and default capabilities.
class HostPlatformApp extends StatelessWidget {
  const HostPlatformApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Set before any screen builds, so every root in Host, including the
    // dialogs, sheets and routes pushed above a screen, takes Host's register.
    CatchRoot.defaultRegister = hostRegister;
    return AppRouterRoot(routerProvider: hostGoRouterProvider);
  }
}
