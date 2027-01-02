import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_tracking_settings_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _TrackingField { meta, google }

final _limits = <Object, CatchFieldLimits>{
  _TrackingField.meta: CatchContractConstraints
      .setOrganizerTrackingSettingsCallablePayloadMetaPixelId
      .limits,
  _TrackingField.google: CatchContractConstraints
      .setOrganizerTrackingSettingsCallablePayloadGoogleMeasurementId
      .limits,
};

/// Provider-free tracking configuration fields; activation remains policy blocked.
class HostTrackingSettingsInputSection extends StatefulWidget {
  const HostTrackingSettingsInputSection({
    super.key,
    required this.current,
    required this.pending,
    required this.onSave,
    required this.onReload,
    this.error,
  });
  final HostTrackingSettings current;
  final bool pending;
  final Object? error;
  final Future<void> Function({
    required String? metaPixelId,
    required String? googleMeasurementId,
    required bool enabled,
  })
  onSave;
  final VoidCallback onReload;

  @override
  State<HostTrackingSettingsInputSection> createState() =>
      _HostTrackingSettingsInputSectionState();
}

class _HostTrackingSettingsInputSectionState
    extends State<HostTrackingSettingsInputSection> {
  static final _metaId = RegExp(r'^[0-9]{5,20}$');
  static final _googleId = RegExp(r'^G-[A-Z0-9]{4,20}$');

  late String _meta = widget.current.metaPixelId ?? '';
  late String _google = widget.current.googleMeasurementId ?? '';

  /// Save was tapped, so a wrong ID says so.
  bool _tried = false;

  bool _valid(String typed, RegExp pattern) =>
      typed.trim().isEmpty || pattern.hasMatch(typed.trim());

  void _save() {
    setState(() => _tried = true);
    if (!_valid(_meta, _metaId) || !_valid(_google, _googleId)) return;
    String? id(String typed) => typed.trim().isEmpty ? null : typed.trim();
    widget.onSave(
      metaPixelId: id(_meta),
      googleMeasurementId: id(_google),
      enabled: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = !widget.current.canEdit;
    final l10n = context.l10n;
    String? problem(String typed, RegExp pattern) =>
        _tried && !_valid(typed, pattern)
        ? l10n.hostsTrackingSettingsInvalidId
        : null;
    return AbsorbPointer(
      absorbing: widget.pending,
      child: CatchFormScope(
        limits: _limits,
        child: CatchStack(
          key: const ValueKey('host-tracking-settings-editor'),
          gap: CatchStackGap.section,
          children: [
            CatchSection(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CatchText(
                      l10n.hostsTrackingSettingsPolicyBlocked,
                      key: const ValueKey('host-tracking-policy-blocked'),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                    if (!widget.current.canEdit) ...[
                      gapH12,
                      CatchText(
                        l10n.hostsTrackingSettingsUnclaimed,
                        key: const ValueKey('host-tracking-unclaimed'),
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                    ],
                  ],
                ),
              ],
            ),
            CatchSection(
              children: [
                CatchTextField(
                  key: const ValueKey('host-tracking-meta-id'),
                  field: _TrackingField.meta,
                  label: l10n.hostsTrackingSettingsMetaId,
                  mode: CatchTextFieldMode.digits,
                  value: _meta,
                  error: problem(_meta, _metaId),
                  onChanged: readOnly
                      ? null
                      : (id) => setState(() => _meta = id),
                ),
                CatchTextField(
                  key: const ValueKey('host-tracking-google-id'),
                  field: _TrackingField.google,
                  label: l10n.hostsTrackingSettingsGoogleId,
                  mode: CatchTextFieldMode.capitals,
                  value: _google,
                  error: problem(_google, _googleId),
                  onChanged: readOnly
                      ? null
                      : (id) => setState(() => _google = id),
                ),
              ],
            ),
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey('host-tracking-enabled'),
                  title: l10n.hostsTrackingSettingsEnabled,
                  value: false,
                  onChanged: null,
                ),
              ],
            ),
            CatchSection(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CatchText(
                      l10n.hostsTrackingSettingsPrivacy,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                    if (widget.error != null) ...[
                      gapH12,
                      CatchLocalizedErrorBanner(
                        widget.error!,
                        context: AppErrorContext.organizer,
                      ),
                      gapH6,
                      CatchText(
                        l10n.hostsTrackingSettingsReloadForConflict,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                    ],
                    gapH12,
                    Wrap(
                      spacing: CatchSpacing.s3,
                      runSpacing: CatchSpacing.s3,
                      children: [
                        CatchButton(
                          key: const ValueKey('host-tracking-save'),
                          label: l10n.hostsTrackingSettingsSaveDisabled,
                          status: widget.pending
                              ? CatchButtonStatus.loading
                              : CatchButtonStatus.idle,
                          onPressed: readOnly ? null : _save,
                        ),
                        CatchButton(
                          label: l10n.hostsTrackingSettingsReload,
                          variant: CatchButtonVariant.secondary,
                          onPressed: widget.onReload,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
