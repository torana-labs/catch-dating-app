import 'dart:async';

import 'package:catch_account/data/app_version_config_provider.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_discovery/actions/profile_location_initializer.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/force_update/force_update_diagnostics.dart';
import 'package:catch_pages/frame/force_update/update_required_screen.dart';
import 'package:catch_pages/frame/notifications/foreground_notification_listener.dart';
import 'package:catch_pages/startup/splash_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/startup/native_splash.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router_root.g.dart';

typedef ForceUpdateRefresh =
    Future<void> Function({
      required bool invalidatePackageInfo,
      bool Function()? shouldInvalidate,
    });

// keepalive: account-free: force-update refresh is the app-wide gate hook used
// by the app shell and test harness across startup route rebuilds.
@visibleForTesting
@Riverpod(keepAlive: true)
ForceUpdateRefresh forceUpdateRefresh(Ref ref) =>
    ({required invalidatePackageInfo, shouldInvalidate}) =>
        _refreshForceUpdateGate(
          ref,
          invalidatePackageInfo: invalidatePackageInfo,
          shouldInvalidate: shouldInvalidate,
        );

class AppRouterRoot extends ConsumerWidget {
  const AppRouterRoot({super.key, required this.routerProvider});

  final ProviderListenable<GoRouter> routerProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goRouter = ref.watch(routerProvider);
    final forceUpdate = ref.watch(forceUpdateRequiredProvider);
    final isOffline = ref.watch(isObviouslyOfflineProvider);
    final isIncomplete = ref.watch(
      unexplainedFailuresProvider.select((errors) => errors.isNotEmpty),
    );
    ref.watch(profileLocationInitializerProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) {
        final l10n = context.l10n;
        return AppConfig.appTitleFor(
          consumerTitle: l10n.appTitleConsumer,
          hostTitle: l10n.appTitleHost,
        );
      },
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: goRouter,
      builder: (context, child) {
        final content = ForceUpdateAsyncBoundary(
          forceUpdate: forceUpdate,
          onRetry: () {
            unawaited(
              ref.read(forceUpdateRefreshProvider)(invalidatePackageInfo: true),
            );
          },
          child: NotificationListener<CatchFailureShownNotification>(
            onNotification: (_) {
              ref.read(unexplainedFailuresProvider.notifier).shown();
              return true;
            },
            child: CatchNoticeOverlay(
              child: ForegroundNotificationListener(
                router: goRouter,
                child: CatchBannerStatusScope(
                  statuses: [
                    if (isOffline)
                      CatchBannerStatus(
                        id: 'connectivity.offline',
                        label: context.l10n.sharedOfflineTitle,
                        message: context.l10n.sharedOfflineBody,
                        icon: CatchIcons.offline,
                        color: CatchTokens.of(context).warning,
                      )
                    else if (isIncomplete)
                      CatchBannerStatus(
                        id: 'load.incomplete',
                        label: context.l10n.sharedIncompleteTitle,
                        message: context.l10n.sharedIncompleteBody,
                        icon: CatchIcons.warning,
                        color: CatchTokens.of(context).warning,
                        actions: [
                          CatchBannerAction(
                            label: context.l10n.sharedActionTryAgain,
                            onPressed: ref
                                .read(unexplainedFailuresProvider.notifier)
                                .retry,
                          ),
                        ],
                      ),
                  ],
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );

        // Packages that still build SDK Material widgets get a theme mapped
        // from this app's theme.
        final bridged = MaterialSdkBridge(child: content);

        if (!AppConfig.shouldShowEnvironmentBanner) {
          return bridged;
        }

        return Banner(
          location: BannerLocation.topStart,
          message: AppConfig.environmentBannerLabel,
          child: bridged,
        );
      },
    );
  }
}

class ForceUpdateAsyncBoundary extends ConsumerStatefulWidget {
  const ForceUpdateAsyncBoundary({
    super.key,
    required this.forceUpdate,
    required this.onRetry,
    required this.child,
    this.refreshOnResume = true,
  });

  final AsyncValue<bool> forceUpdate;
  final VoidCallback onRetry;
  final Widget child;
  final bool refreshOnResume;

  @override
  ConsumerState<ForceUpdateAsyncBoundary> createState() =>
      _ForceUpdateAsyncBoundaryState();
}

class _ForceUpdateAsyncBoundaryState
    extends ConsumerState<ForceUpdateAsyncBoundary>
    with WidgetsBindingObserver {
  bool _nativeSplashRemovalScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.refreshOnResume || state != AppLifecycleState.resumed) {
      return;
    }

    unawaited(
      ref.read(forceUpdateRefreshProvider)(
        invalidatePackageInfo: false,
        shouldInvalidate: () => mounted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A known answer wins, even mid-refresh or beside a newer error; then any
    // error, a retry included; the splash holds only a first load.
    final forceUpdate = catchAsyncStateFromAsyncValue(widget.forceUpdate);
    if (forceUpdate.hasData) {
      _scheduleNativeSplashRemoval();
      return forceUpdate.value! ? const UpdateRequiredScreen() : widget.child;
    }

    if (forceUpdate.error case final error?) {
      _scheduleNativeSplashRemoval();
      return ForceUpdateCheckErrorScreen(error: error, onRetry: widget.onRetry);
    }

    return const SplashScreen();
  }

  void _scheduleNativeSplashRemoval() {
    if (_nativeSplashRemovalScheduled || kIsWeb) return;
    _nativeSplashRemovalScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NativeSplash.remove();
    });
  }
}

Future<void> _refreshForceUpdateGate(
  Ref ref, {
  required bool invalidatePackageInfo,
  bool Function()? shouldInvalidate,
}) async {
  try {
    await ref.read(firebaseRemoteConfigProvider).fetchAndActivate();
  } catch (error, stackTrace) {
    // Best-effort refresh: the force-update gate keeps serving the last
    // activated values, but the failure is normalized and logged (not silently
    // swallowed) so a real Remote Config misconfig stays observable.
    logAppError(
      error,
      stackTrace: stackTrace,
      context: const AppErrorContext(
        operation: AppOperation.runtime,
        action: 'refresh the force-update gate',
        resource: 'remote_config',
      ),
      logError: ref.read(errorLoggerProvider),
    );
  }

  if (shouldInvalidate?.call() == false) return;

  ref.invalidate(appVersionConfigProvider);
  if (invalidatePackageInfo) {
    ref.invalidate(appPackageInfoProvider);
  }
  ref.invalidate(forceUpdateRequiredProvider);
}

class ForceUpdateCheckErrorScreen extends StatelessWidget {
  const ForceUpdateCheckErrorScreen({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final diagnostic = forceUpdateDevelopmentDiagnostic(error);
    final l10n = context.l10n;

    return CatchErrorScaffold(
      icon: CatchIcons.offline,
      title: l10n.loadFailedTheAppVersion,
      message: l10n.sharedForceUpdateCheckErrorBody,
      onRetry: onRetry,
      retryLabel: l10n.sharedActionTryAgain,
      footer: diagnostic == null
          ? null
          : CatchText(
              diagnostic,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
              align: TextAlign.center,
            ),
    );
  }
}
