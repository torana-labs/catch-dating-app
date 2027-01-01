// architecture: provider-free
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/cross_paths_event_consent_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class CrossPathsEventConsentSection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (!state.visible) return const SizedBox.shrink();

    return CatchSection(
      title: context.l10n.crossPathsEventConsentSectionTitleCrossPaths,
      children: [
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchField.toggle(
          copy: catchFieldCopy(context.l10n),
          key: const ValueKey('cross_paths.event_consent.toggle'),
          contract: CatchContractConstraints
              .setCrossPathsEventConsentCallablePayloadEnabled,
          title: context
              .l10n
              .crossPathsEventConsentSectionTitleMeetPeopleAtThisEvent,
          body: context.l10n.crossPathsEventConsentSectionBodyConsentDisclosure,
          icon: CatchIcons.like,
          value: state.enabled,
          status: state.pending
              ? CatchFieldStatus.saving
              : CatchFieldStatus.idle,
          helperText: state.unavailable
              ? context.l10n.crossPathsEventConsentSectionBodyConsentUnavailable
              : null,
          onChanged: state.canChange ? onChanged : null,
        ),
      ],
    );
  }
}
