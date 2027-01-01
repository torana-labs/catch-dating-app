import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/form_profile_draft.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A typed field in the participant's explicit profile review.
/// The parent owns draft changes, text controllers and claim acknowledgement.
class FormProfileValueField extends StatelessWidget {
  const FormProfileValueField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.draft,
    required this.controller,
    required this.onChanged,
  });
  final String fieldKey, label;
  final FormProfileDraft draft;
  final TextEditingController controller;
  final ValueChanged<Object?> onChanged;
  bool get selectedKey => draft.review.fields.any(
    (field) =>
        draft.selected.contains(field.questionId) &&
        (field.definition?.privateProfilePath ?? field.canonicalFieldId) ==
            fieldKey,
  );

  @override
  Widget build(BuildContext context) {
    final key = fieldKey;
    final l10n = context.l10n;
    final contract =
        CatchContractConstraints.all[key == 'linkedinUrl'
            ? 'claimParticipantFormProfileCallablePayload.reviewedLinkedinUrl'
            : 'claimParticipantFormProfileCallablePayload.profile.$key'];
    final values = FormProfileDraft.choices(key);
    final value = draft.profile[key];
    if (key == 'languages' || key == 'interestedInGenders') {
      return CatchFieldLanes.single(
        child: CatchMultiChoiceField<String>(
          key: ValueKey('edit-$key'),
          label: label,
          optional: true,
          values: value is List ? value.cast<String>().toSet() : const {},
          options: [
            for (final MapEntry(key: name, value: word) in values.entries)
              CatchSelectionMenuItem(value: name, label: word),
          ],
          onChanged: (values) => onChanged(values.toList()),
        ),
      );
    }
    if (values.isNotEmpty) {
      return CatchFieldLanes.single(
        child: CatchField<String>.select(
          copy: catchFieldCopy(l10n),
          key: ValueKey('edit-$key'),
          title: label,
          contract: contract,
          contractValueBuilder: (v) => v,
          values: values.keys.toList(),
          itemLabelBuilder: (v) => values[v]!,
          value: values.containsKey(value) ? value as String : null,
          onValidate: (v) =>
              (FormProfileDraft.requiredKeys.contains(key) || selectedKey) &&
                  v == null
              ? l10n.formProfileRequired
              : null,
          onChanged: (v) => onChanged(v),
        ),
      );
    }
    if (key == 'city') {
      final cities = {
        for (final city in defaultCityOptions)
          city.effectiveMarketId: city.label,
      };
      return CatchFieldLanes.single(
        child: CatchField<String>.select(
          copy: catchFieldCopy(l10n),
          key: ValueKey('edit-$key'),
          title: label,
          contract: contract,
          contractValueBuilder: (v) => v,
          values: cities.keys.toList(),
          itemLabelBuilder: (v) => cities[v]!,
          value: cities.containsKey(value) ? value as String : null,
          onChanged: (v) => onChanged(v),
        ),
      );
    }
    if (key == 'dateOfBirth') {
      final parsed = value is String ? DateTime.tryParse(value) : null;
      // "1994-02-31" reads as a day in March; nobody was born on it.
      final birthday = parsed?.toIso8601String().split('T').first == value
          ? parsed
          : null;
      final latest = latestAllowedDateOfBirth(today: DateTime.now());
      return CatchFieldLanes.single(
        child: FormField<String>(
          key: ValueKey('check-$key'),
          initialValue: value is String ? value : null,
          validator: (_) => birthday == null
              ? l10n.formProfileRequired
              : birthday.isAfter(latest)
              ? l10n.formProfileDateHint
              : null,
          builder: (check) => CatchDateField(
            key: ValueKey('edit-$key'),
            label: label,
            value: birthday,
            weekday: false,
            opensOn: DateTime(2000),
            first: DateTime(1920),
            last: latest,
            help: l10n.formProfileDateHint,
            error: check.errorText,
            onChanged: (day) {
              final picked = day!.toIso8601String().split('T').first;
              check.didChange(picked);
              onChanged(picked);
            },
          ),
        ),
      );
    }
    return CatchFieldLanes.single(
      child: CatchField.input(
        copy: catchFieldCopy(l10n),
        key: ValueKey('edit-$key'),
        title: label,
        contract: contract,
        controller: controller,
        keyboardType: switch (key) {
          'height' => TextInputType.number,
          'email' => TextInputType.emailAddress,
          'linkedinUrl' => TextInputType.url,
          _ => TextInputType.text,
        },
        onValidate: (value) {
          final text = value?.trim() ?? '';
          if ((FormProfileDraft.requiredKeys.contains(key) || selectedKey) &&
              text.isEmpty) {
            return l10n.formProfileRequired;
          }
          return null;
        },
        onChanged: (value) =>
            onChanged(key == 'height' ? int.tryParse(value) : value.trim()),
      ),
    );
  }
}
