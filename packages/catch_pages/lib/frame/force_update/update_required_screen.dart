import 'package:catch_account/data/app_version_config_provider.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/force_update/update_required_controller.dart';
import 'package:catch_pages/frame/force_update/update_required_keys.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Blocking screen shown when the running app version is below [minVersion].
///
/// The user cannot dismiss this screen — the only action is to go to the store.
class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opening = ref.watch(UpdateRequiredController.openStoreMutation);
    return UpdateRequiredBody(
      error: failedMutationError(opening),
      onUpdateNow: () =>
          UpdateRequiredController.openStoreMutation.run(ref, (tx) async {
            final opened = await tx
                .get(updateRequiredControllerProvider)
                .openStore(
                  platform: defaultTargetPlatform,
                  config: ref.read(appVersionConfigProvider),
                );
            if (opened) return;
            throw const ExternalActionException(
              'Could not open the app store. Please update ${Brand.name} '
              'from your device\'s app store.',
            );
          }).ignore(),
    );
  }
}

/// Provider-free full-screen update prompt rendered by [UpdateRequiredScreen].
///
/// Drawn as the app's standard empty state, like the other full-screen
/// states: an icon tile, a section title, a short message and one action.
class UpdateRequiredBody extends StatelessWidget {
  const UpdateRequiredBody({super.key, required this.onUpdateNow, this.error});

  final VoidCallback onUpdateNow;

  /// Why the store did not open.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchScreen(
      body: CatchEmptyState(
        icon: CatchIcons.appUpdate,
        title: l10n.forceUpdateUpdateRequiredScreenTextUpdateRequired,
        message: l10n.forceUpdateUpdateRequiredScreenTextANewVersionOf,
        actions: [
          if (error case final error?) CatchLocalizedErrorBanner(error),
          CatchButton(
            key: UpdateRequiredKeys.updateNowButton,
            label: l10n.forceUpdateUpdateRequiredScreenLabelUpdateNow,
            onPressed: onUpdateNow,
            leading: CatchIcon(CatchIcons.openExternal),
          ),
        ],
      ),
    );
  }
}
