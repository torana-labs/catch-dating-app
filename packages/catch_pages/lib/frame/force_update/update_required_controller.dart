import 'package:catch_account/domain/app_version_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'update_required_controller.g.dart';

// keepalive: account-free: update-required controller handles global
// store/deep-link actions outside individual feature routes.
@Riverpod(keepAlive: true)
UpdateRequiredController updateRequiredController(Ref ref) =>
    UpdateRequiredController(ref.watch(externalLinkControllerProvider));

class UpdateRequiredController {
  const UpdateRequiredController(this._links);

  /// Opening the store; a store that does not open is its failure.
  static final openStoreMutation = Mutation<void>();

  final ExternalLinkController _links;

  Future<bool> openStore({
    required TargetPlatform platform,
    required AppVersionConfig config,
  }) async {
    final url = switch (platform) {
      TargetPlatform.iOS => config.storeUrlIos,
      _ => config.storeUrlAndroid,
    };

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return false;

    return _links.openExternal(uri);
  }
}
