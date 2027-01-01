import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/schema_contracts/field_value_validation.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';

/// Returns null if [value] is empty or null; otherwise validates that the
/// trimmed value is a positive integer >= 1.
String? positiveOptionalValidator(String? value, AppLocalizations l10n) {
  if (value == null || value.trim().isEmpty) return null;
  final n = int.tryParse(value.trim());
  if (n == null || n < 1) return l10n.sharedValidationMinimumOne;
  return null;
}

/// Returns 'Required' if [value] is empty or null; otherwise validates that
/// the trimmed value is a positive integer >= 1.
String? positiveRequiredValidator(String? value, AppLocalizations l10n) {
  if (value == null || value.trim().isEmpty) {
    return l10n.sharedValidationRequired;
  }
  final n = int.tryParse(value.trim());
  if (n == null || n < 1) return l10n.sharedValidationMinimumOne;
  return null;
}

/// Returns null if the major-unit amount in [value] is above zero, which may
/// have cents; otherwise why not.
String? positiveAmountValidator(String? value, AppLocalizations l10n) {
  if (value == null || value.trim().isEmpty) {
    return l10n.sharedValidationRequired;
  }
  return isPositiveAmount(value) ? null : l10n.sharedValidationAmountAboveZero;
}

/// Whether the major-unit amount in [value] is above zero.
bool isPositiveAmount(String? value) =>
    (num.tryParse(value?.trim() ?? '') ?? 0) > 0;

/// Whether the server takes [code]: 4 to 64 letters, numbers, dashes and
/// underscores.
bool isInviteCode(String code) => acceptsContractValue(
  CatchContractConstraints
      .updateEventCallablePayloadFieldsPrivateAccessInviteCode,
  code,
);

/// Validates an invite code: what [isInviteCode] takes, or why not.
String? inviteCodeValidator(String? value, AppLocalizations l10n) {
  final code = value?.trim() ?? '';
  if (code.isEmpty) return l10n.sharedValidationRequired;
  if (code.length < 4) return l10n.sharedValidationInviteCodeMinimum;
  if (code.length > 64) return l10n.sharedValidationInviteCodeMaximum;
  return isInviteCode(code) ? null : l10n.sharedValidationInviteCodeLetters;
}

/// Resolves an [EventCancellationPolicyId] to its [EventCancellationPolicy].
EventCancellationPolicy policyFor(EventCancellationPolicyId id) {
  return switch (id) {
    EventCancellationPolicyId.notApplicable =>
      const EventCancellationPolicy.notApplicable(),
    EventCancellationPolicyId.flexible =>
      const EventCancellationPolicy.flexible(),
    EventCancellationPolicyId.standard =>
      const EventCancellationPolicy.standard(),
    EventCancellationPolicyId.strict => const EventCancellationPolicy.strict(),
  };
}
