// architecture: provider-free
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/cross_paths_event_consent_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class CrossPathsEventConsentSection extends StatefulWidget {
  const CrossPathsEventConsentSection({
    super.key,
    required this.state,
    required this.onChanged,
    this.error,
  });

  final CrossPathsEventConsentSectionState state;
  final ValueChanged<bool>? onChanged;

  /// Why the last change did not go through.
  final Object? error;

  @override
  State<CrossPathsEventConsentSection> createState() =>
      _CrossPathsEventConsentSectionState();
}

class _CrossPathsEventConsentSectionState
    extends State<CrossPathsEventConsentSection> {
  /// What the switch was set to, until the saved choice arrives with it or the
  /// change fails.
  bool? _asked;

  @override
  void didUpdateWidget(CrossPathsEventConsentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.error != null ||
        (!widget.state.pending &&
            widget.state.enabled != oldWidget.state.enabled)) {
      _asked = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final onChanged = widget.onChanged;
    if (!state.visible) return const SizedBox.shrink();

    return CatchSection(
      title: context.l10n.crossPathsEventConsentSectionTitleCrossPaths,
      children: [
        if (widget.error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchSettingRow(
          key: const ValueKey('cross_paths.event_consent.toggle'),
          contract: CatchContractConstraints
              .setCrossPathsEventConsentCallablePayloadEnabled,
          title: context
              .l10n
              .crossPathsEventConsentSectionTitleMeetPeopleAtThisEvent,
          support: [
            context.l10n.crossPathsEventConsentSectionBodyConsentDisclosure,
            if (state.unavailable)
              context.l10n.crossPathsEventConsentSectionBodyConsentUnavailable,
          ].join('\n'),
          value: _asked ?? state.enabled,
          onChanged: state.canChange && onChanged != null
              ? (value) {
                  if (state.pending) return;
                  setState(() => _asked = value);
                  onChanged(value);
                }
              : null,
        ),
      ],
    );
  }
}
