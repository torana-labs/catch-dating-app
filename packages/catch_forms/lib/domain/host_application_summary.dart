import 'package:catch_forms/domain/forms/form_operation_fields.dart';

enum HostApplicationReviewStatus {
  submitted,
  inReview,
  approved,
  waitlisted,
  declined,
  withdrawn,
}

/// The organizer team's own pile for someone nobody has answered yet: a
/// plan, not a decision, and never shown to them. To sort is no pile.
enum HostApplicationPile {
  letIn,
  maybe,
  notNow;

  static HostApplicationPile? fromNullable(Object? value) => value == null
      ? null
      : formOperationEnumByName(values, '$value', 'application pile');
}

/// What became of one move: it was saved, someone had answered them already,
/// the note had changed meanwhile, or they left.
enum HostApplicationSortOutcome { saved, decided, changed, unavailable }

/// What became of one person when their pile was sent. Everyone but [sent]
/// is still where they were.
enum HostApplicationAnswerOutcome {
  sent,

  /// Someone on the team had answered them already.
  answered,

  /// They left the pile meanwhile.
  moved,

  /// They withdrew, or are gone.
  unavailable,

  /// They left no phone or email to add them to People by.
  noContact,

  /// They match more than one person in People.
  duplicate,

  /// The event has no place left for them.
  full,

  /// The event's booking rules keep them out.
  notAllowed,

  /// It did not go through, and can be sent again.
  failed,
}

enum HostApplicationSourceKind { native, tabularImport, connector }

class HostApplicationSummary {
  const HostApplicationSummary({
    required this.applicationId,
    required this.formId,
    required this.formVersionId,
    required this.targetKind,
    required this.targetId,
    required this.applicantDisplayName,
    required this.reviewStatus,
    required this.sourceKind,
    required this.providerId,
    required this.submittedAt,
    required this.revision,
    this.pile,
  });

  factory HostApplicationSummary.fromMap(Map<Object?, Object?> map) =>
      HostApplicationSummary(
        applicationId: formOperationRequiredString(map, 'applicationId'),
        formId: formOperationRequiredString(map, 'formId'),
        formVersionId: formOperationRequiredString(map, 'formVersionId'),
        targetKind: formOperationRequiredString(map, 'targetKind'),
        targetId: formOperationNullableString(map['targetId']),
        applicantDisplayName: formOperationRequiredString(
          map,
          'applicantDisplayName',
        ),
        reviewStatus: formOperationEnumByName(
          HostApplicationReviewStatus.values,
          formOperationRequiredString(map, 'reviewStatus'),
          'application review status',
        ),
        sourceKind: formOperationEnumByName(
          HostApplicationSourceKind.values,
          formOperationRequiredString(map, 'sourceKind'),
          'application source',
        ),
        providerId: formOperationNullableString(map['providerId']),
        submittedAt: formOperationDateTime(map, 'submittedAtMillis'),
        revision: formOperationRequiredInt(map, 'revision'),
        pile: HostApplicationPile.fromNullable(map['pile']),
      );

  final String applicationId;
  final String formId;
  final String formVersionId;
  final String targetKind;
  final String? targetId;
  final String applicantDisplayName;
  final HostApplicationReviewStatus reviewStatus;
  final HostApplicationSourceKind sourceKind;
  final String? providerId;
  final DateTime submittedAt;
  final int revision;

  /// Null when it is still to sort, or already answered.
  final HostApplicationPile? pile;
}
