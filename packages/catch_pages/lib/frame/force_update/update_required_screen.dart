import 'dart:async';

import 'package:catch_account/data/app_version_config_provider.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/force_update/update_required_controller.dart';
import 'package:catch_pages/frame/force_update/update_required_keys.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Blocking screen shown when the running app version is below [minVersion].
///
/// The user cannot dismiss this screen — the only action is to go to the store.
class UpdateRequiredScreen extends ConsumerStatefulWidget {
  const UpdateRequiredScreen({super.key});

  @override
  ConsumerState<UpdateRequiredScreen> createState() =>
      _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends ConsumerState<UpdateRequiredScreen> {
  Object? _error;

  @override
  Widget build(BuildContext context) => UpdateRequiredBody(
    onUpdateNow: () => unawaited(_openStore()),
    error: _error,
  );

  Future<void> _openStore() async {
    setState(() => _error = null);
    Object? error;
    try {
      final opened = await ref
          .read(updateRequiredControllerProvider)
          .openStore(
            platform: defaultTargetPlatform,
            config: ref.read(appVersionConfigProvider),
          );
      if (!opened) {
        error = const ExternalActionException(
          'Could not open the app store. Please update ${Brand.name} '
          'from your device\'s app store.',
        );
      }
    } on Object catch (failure) {
      error = failure;
    }
    if (mounted) setState(() => _error = error);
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
