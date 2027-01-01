import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Why Next, Publish or a photo did not go through, over the buttons until the
/// host changes something or tries again.
class CreateFailureNotice extends StatelessWidget {
  const CreateFailureNotice({super.key, required this.state});

  final CreateFlowState state;

  /// Whether there is something to say.
  static bool isNeeded(CreateFlowState state) =>
      _error(state) != null || state.publishRefused;

  /// A photo is sent while the host is on a later step, so its failure shows
  /// here there. The first step says it under the photos.
  static Object? _error(CreateFlowState state) =>
      state.error ??
      (state.step == CreateStep.basics && !state.showsWhatsLeft
          ? null
          : state.photoError);

  @override
  Widget build(BuildContext context) => switch (_error(state)) {
    final error? => CatchLocalizedErrorBanner(
      error,
      context: AppErrorContext.event,
    ),
    null => CatchNotice.inline(
      tone: CatchNoticeTone.danger,
      body: context.l10n.hostCreatePublishRefused,
    ),
  };
}
