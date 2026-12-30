import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/startup/splash_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The loading route: a plain loading state, or the guest profile read the
/// redirect is waiting on, with its retry.
class RouteLoadingScreen extends ConsumerWidget {
  const RouteLoadingScreen({super.key, required this.isHostApp});

  final bool isHostApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const loading = CatchStateViewport.loading(accountForBottomOverlay: false);
    final auth = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final needsProfile = !isHostApp && !auth.isFetching && auth.value != null;
    // Host holds its startup frame instead: the wordmark in the brand band on
    // white, where its startup screen draws it.
    final holdHostBrand = isHostApp && auth.isFetching;
    return CatchScreen.fixed(
      body: holdHostBrand
          ? const Align(
              alignment: Alignment.topCenter,
              child: StartupBrandHeader(appRole: AppRole.host),
            )
          : needsProfile
          ? CatchStateViewport(
              accountForBottomOverlay: false,
              child: CatchAsyncBoundary<UserProfile?>(
                value: ref.watch(watchUserProfileProvider),
                errorContext: AppErrorContext.profile,
                errorTitle: context.l10n.loadFailedYourProfile,
                retainDataOn: const {},
                onRetry: () => ref.invalidate(watchUserProfileProvider),
                loadingBuilder: (_) => loading,
                // The router refresh resumes the destination once resolved.
                builder: (_, _) => loading,
              ),
            )
          : loading,
    );
  }
}
