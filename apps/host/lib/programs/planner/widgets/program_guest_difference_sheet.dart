import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which of a guest's details are right: every value each one was given, the
/// one in use picked. Saving answers them all.
class HostProgramGuestDifferenceSheet extends StatefulWidget {
  const HostProgramGuestDifferenceSheet({
    super.key,
    required this.guest,
    required this.onSave,
  });

  final ProgramGuestDifference guest;

  /// Saves the answers; false when it did not work.
  final Future<bool> Function(
    Map<ProgramGuestField, ProgramGuestFieldOption> choices,
  )
  onSave;

  @override
  State<HostProgramGuestDifferenceSheet> createState() =>
      _HostProgramGuestDifferenceSheetState();
}

class _HostProgramGuestDifferenceSheetState
    extends State<HostProgramGuestDifferenceSheet> {
  late final _choices = {
    for (final MapEntry(:key, :value) in widget.guest.fields.entries)
      key: value.first,
  };
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(Map.unmodifiable(_choices));
    if (!mounted) return;
    setState(() => _saving = false);
    // Closed by hand meanwhile: a pop would take the page under it.
    if (saved && (ModalRoute.isCurrentOf(context) ?? false)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      title: widget.guest.displayName,
      subtitle: l10n.hostProgramImportDifferencesHelp,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-difference-save'),
        label: l10n.hostProgramSave,
        role: CatchButtonEmphasis.commit,
        status: _saving ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        onPressed: _saving ? null : () => unawaited(_save()),
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          for (final MapEntry(key: field, value: options)
              in widget.guest.fields.entries)
            CatchSection(
              kicker: programGuestFieldLabel(l10n, field),
              children: [
                for (final option in options)
                  CatchMenuRow<ProgramGuestFieldOption>.sheet(
                    key: ValueKey<String>(
                      'host-programme-difference-${option.assertionId}',
                    ),
                    item: CatchMenuItem<ProgramGuestFieldOption>(
                      value: option,
                      label:
                          option.value ?? l10n.hostProgramImportDifferenceEmpty,
                      sublabel: _source(l10n, option),
                      selected: _choices[field] == option,
                      variant: CatchMenuItemVariant.choice,
                      enabled: !_saving,
                    ),
                    onSelected: (value, _) =>
                        setState(() => _choices[field] = value),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _source(AppLocalizations l10n, ProgramGuestFieldOption option) {
    final date = AppTimeFormatters.weekdayDayMonth(option.observedAt);
    return [
      if (option.current) l10n.hostProgramImportDifferenceInUse,
      if (option.fromList)
        l10n.hostProgramImportDifferenceFromList(date: date)
      else
        l10n.hostProgramImportDifferenceTyped(date: date),
    ].join(' · ');
  }
}

String programGuestFieldLabel(AppLocalizations l10n, ProgramGuestField field) =>
    switch (field) {
      ProgramGuestField.displayName => l10n.hostProgramImportName,
      ProgramGuestField.phoneE164 => l10n.hostProgramSetupPhone,
      ProgramGuestField.email => l10n.programsGuestsEmailLabel,
    };
