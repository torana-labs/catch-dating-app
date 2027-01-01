import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event's offer settings before they are read: the ways to pay as grey
/// shapes, or why they didn't load.
class HostOfferSettingsUnreadBody extends StatelessWidget {
  const HostOfferSettingsUnreadBody({
    super.key,
    this.error,
    required this.onRetry,
  });

  /// Null while they are on their way.
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => CatchDataBody<HostOfferSettingsMode?>(
    data: switch (error) {
      null => const CatchData.loading(),
      final error => catchDataFailed(
        context,
        error,
        failed: context.l10n.hostsEventPreferenceError,
        errorContext: AppErrorContext.event,
        onRetry: onRetry,
      ),
    },
    sample: null,
    sectionsBuilder: (mode) => [
      HostOfferSettingsModeSection(
        mode: mode,
        expanded: true,
        editable: true,
        checkoutAvailable: true,
        onSelected: (_) {},
        onChange: () {},
      ),
    ],
  );
}
