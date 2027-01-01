import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/domain/form_profile_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A typed field in the participant's explicit profile review.
/// The parent owns draft changes and claim acknowledgement. Text and numbers
/// check themselves with the form around them; a field that is picked says it
/// is missing once [showMissing] is set.
class FormProfileValueField extends StatelessWidget with CatchOutlinedField {
  const FormProfileValueField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.draft,
    required this.onChanged,
    this.showMissing = false,
  });

  final String fieldKey, label;
  final FormProfileDraft draft;
  final ValueChanged<Object?> onChanged;
  final bool showMissing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final key = fieldKey;
    final fieldValueKey = ValueKey<String>('edit-$key');
    final value = draft.valueOf(key);
    final missing = showMissing && draft.misses(key, now: DateTime.now())
        ? l10n.formProfileRequired
        : null;
    final choices = key == 'city'
        ? {
            for (final city in defaultCityOptions)
              city.effectiveMarketId: city.label,
          }
        : FormProfileDraft.choices(key);

    if (FormProfileDraft.severalKeys.contains(key)) {
      final chosen = value is List ? value.cast<String>() : const <String>[];
      return CatchControlField(
        key: fieldValueKey,
        label: label,
        child: CatchStack(
          direction: CatchStackDirection.row,
          wrap: true,
          gap: CatchStackGap.g6,
          children: [
            for (final MapEntry(key: id, value: name) in choices.entries)
              CatchChip.choice(
                label: name,
                selected: chosen.contains(id),
                mode: CatchChipMode.multiple,
                onPressed: () => onChanged([
                  for (final other in choices.keys)
                    if ((other == id) != chosen.contains(other)) other,
                ]),
              ),
          ],
        ),
      );
    }
    if (choices.isNotEmpty) {
      return CatchChoiceField<String>(
        key: fieldValueKey,
        label: label,
        value: choices.containsKey(value) ? value! as String : null,
        options: [
          for (final MapEntry(key: id, value: name) in choices.entries)
            CatchSelectionMenuItem(value: id, label: name),
        ],
        error: missing,
        onChanged: onChanged,
      );
    }
    if (key == 'dateOfBirth') {
      final date = value is String ? DateTime.tryParse(value) : null;
      return CatchPickerField(
        key: fieldValueKey,
        label: label,
        text: date == null ? null : AppTimeFormatters.monthDayYear(date),
        icon: CatchIcons.date,
        help: l10n.formProfileDateHint,
        // A date that is there is too late: say the age, not that it is missing.
        error: missing == null || date == null
            ? missing
            : l10n.formProfileDateHint,
        onOpen: () => _pickBirthDate(context, date),
      );
    }

    final contract =
        CatchContractConstraints.all[key == 'linkedinUrl'
            ? 'claimParticipantFormProfileCallablePayload.reviewedLinkedinUrl'
            : 'claimParticipantFormProfileCallablePayload.profile.$key'];
    final limits = contract?.limits ?? const CatchFieldLimits();
    // The label is the form's question, so "{label} is required" would not read.
    final error = showMissing && (missing != null || _breaks(limits, value))
        ? l10n.formProfileRequired
        : null;
    return CatchFormScope(
      limits: {key: draft.needs(key) ? limits.needed : limits.whenGiven},
      child: key == 'height'
          ? CatchNumberField(
              // No contract: the limits above are looked up by the key at run time.
              key: fieldValueKey,
              field: key,
              label: label,
              value: value is num ? value : null,
              error: error,
              onChanged: (height) => onChanged(height?.toInt()),
            )
          : CatchTextField(
              // No contract: the limits above are looked up by the key at run time.
              key: fieldValueKey,
              field: key,
              label: label,
              value: value is String ? value : '',
              error: error,
              mode: switch (key) {
                'displayName' || 'firstName' => CatchTextFieldMode.name,
                'email' => CatchTextFieldMode.email,
                'linkedinUrl' => CatchTextFieldMode.web,
                _ => CatchTextFieldMode.sentence,
              },
              onChanged: onChanged,
            ),
    );
  }

  static bool _breaks(CatchFieldLimits limits, Object? value) =>
      switch (value) {
        final String text when text.trim().isNotEmpty =>
          limits.pattern != null &&
              !RegExp(limits.pattern!).hasMatch(text.trim()),
        final num number =>
          number < (limits.min ?? number) || number > (limits.max ?? number),
        _ => false,
      };

  Future<void> _pickBirthDate(BuildContext context, DateTime? date) async {
    final newest = FormProfileDraft.latestBirthDate(DateTime.now());
    // The server takes ages up to 120.
    final oldest = DateTime(newest.year - 102);
    final picked = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: date == null || date.isAfter(newest)
          ? newest
          : date.isBefore(oldest)
          ? oldest
          : date,
      firstDate: oldest,
      lastDate: newest,
      title: label,
    );
    if (picked != null) {
      onChanged(picked.toIso8601String().split('T').first);
    }
  }
}
