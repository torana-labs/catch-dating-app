part of '../event_success_companion_screen.dart';

/// Whether the host puts this guest in groups or pairs.
class IncludeMeField extends StatelessWidget {
  const IncludeMeField({
    super.key,
    required this.label,
    required this.included,
    required this.busy,
    required this.onChanged,
  });

  final String label;
  final bool included;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      children: [
        CatchSettingRow(
          title: label,
          value: included,
          contract: CatchContractConstraints
              .mobileFormStateEventSuccessLiveCardIncluded,
          onChanged: busy ? null : onChanged,
        ),
      ],
    );
  }
}

@immutable
class SelfCheckInActionState {
  const SelfCheckInActionState({this.isCheckingIn = false});

  final bool isCheckingIn;
}
