import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Filter forms: one type and one status, each one choice with all of them
/// first. A choice applies as it is tapped; Done only closes the sheet.
class HostFormsFilterSheet extends StatelessWidget {
  const HostFormsFilterSheet({
    super.key,
    required this.purpose,
    required this.status,
    required this.onPurpose,
    required this.onStatus,
    required this.onDone,
  });

  /// Null shows every type.
  final HostFormPurpose? purpose;

  /// Null shows every status.
  final HostFormLifecycleStatus? status;
  final ValueChanged<HostFormPurpose?> onPurpose;
  final ValueChanged<HostFormLifecycleStatus?> onStatus;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget choice<T extends Enum>(
      T? value,
      String label, {
      required T? chosen,
      required ValueChanged<T?> onChoose,
    }) => CatchMenuRow<T?>.sheet(
      key: ValueKey<String>('host-forms-filter-$T-${value?.name ?? 'all'}'),
      item: CatchMenuItem<T?>(
        value: value,
        label: label,
        selected: value == chosen,
        variant: CatchMenuItemVariant.choice,
      ),
      onSelected: (value, _) => onChoose(value),
    );
    return CatchSheet.standard(
      title: l10n.hostMessagesFilter,
      trailing: purpose == null && status == null
          ? null
          : CatchButton(
              key: const ValueKey<String>('host-forms-filter-reset'),
              label: l10n.hostFiltersResetAll,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: () {
                onPurpose(null);
                onStatus(null);
              },
            ),
      pinFooter: true,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-forms-filter-done'),
        label: l10n.hostMessagesFilterDone,
        role: CatchButtonEmphasis.commit,
        onPressed: onDone,
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchSection(
            kicker: l10n.hostFormsFilterType,
            children: [
              choice<HostFormPurpose>(
                null,
                l10n.hostFormsFilterAnyType,
                chosen: purpose,
                onChoose: onPurpose,
              ),
              for (final option in HostFormPurpose.values)
                choice<HostFormPurpose>(
                  option,
                  hostFormKindPlural(l10n, option),
                  chosen: purpose,
                  onChoose: onPurpose,
                ),
            ],
          ),
          CatchSection(
            kicker: l10n.hostFormsFilterStatus,
            children: [
              choice<HostFormLifecycleStatus>(
                null,
                l10n.hostFormsFilterAnyStatus,
                chosen: status,
                onChoose: onStatus,
              ),
              for (final option in const [
                HostFormLifecycleStatus.published,
                HostFormLifecycleStatus.draft,
                HostFormLifecycleStatus.paused,
                HostFormLifecycleStatus.archived,
              ])
                choice<HostFormLifecycleStatus>(
                  option,
                  hostFormStatusText(l10n, option),
                  chosen: status,
                  onChoose: onStatus,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
