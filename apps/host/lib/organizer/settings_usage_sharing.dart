import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The switch for sharing how the app is used. It is off until the host
/// turns it on, and the choice stays on this device.
class SettingsUsageSharingRow extends StatelessWidget {
  const SettingsUsageSharingRow({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;

  /// Null while another settings change is being saved.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchIndexRow(
      title: l10n.hostAnalyticsPrivacyTitle,
      density: CatchIndexRowSize.regular,
      end: CatchRowEnd.control(
        CatchToggleInput(
          key: const ValueKey<String>('settings-share-usage'),
          value: value,
          semanticLabel: l10n.hostAnalyticsPrivacyTitle,
          contractExemption: 'A choice kept on this device, never in Firestore',
          onChanged: onChanged,
        ),
      ),
      onTap: null,
    );
  }
}

/// Says what is shared and for how long before sharing starts. Returns true
/// only when the host agrees; it saves nothing itself.
Future<bool?> showHostAnalyticsConsentDialog(BuildContext context) =>
    showCatchAdaptiveDialog<bool>(
      context: context,
      title: context.l10n.hostAnalyticsPrivacyTitle,
      message: context.l10n.hostAnalyticsPrivacyBody,
      actions: [
        CatchDialogAction(
          label: context.l10n.hostAnalyticsPrivacyDeny,
          value: false,
        ),
        CatchDialogAction(
          label: context.l10n.hostAnalyticsPrivacyAllow,
          value: true,
        ),
      ],
    );
