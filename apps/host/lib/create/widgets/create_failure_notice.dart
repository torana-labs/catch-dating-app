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
      state.error != null || state.publishRefused;

  @override
  Widget build(BuildContext context) => switch (state.error) {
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
