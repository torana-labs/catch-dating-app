part of '../event_success_companion_screen.dart';

/// Whether the host puts this guest in groups or pairs.
class IncludeMeField extends StatelessWidget {
  const IncludeMeField({
    super.key,
    required this.label,
    required this.included,
    required this.busy,
    required this.onChanged,
    this.error,
  });

  final String label;
  final bool included;
  final bool busy;
  final ValueChanged<bool> onChanged;

  /// Why the last change did not go through.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      children: [
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchSettingRow(
          title: label,
          value: included,
          contract: CatchContractConstraints
              .mobileFormStateEventSuccessLiveCardIncluded,
          onChanged: (included) {
            if (!busy) onChanged(included);
          },
        ),
      ],
    );
  }
}

@immutable
class SelfCheckInActionState {
  const SelfCheckInActionState({this.isCheckingIn = false, this.error});

  final bool isCheckingIn;

  /// Why the last check-in did not go through.
  final Object? error;
}
