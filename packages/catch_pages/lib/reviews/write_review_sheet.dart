import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/review_star_copy.dart';
import 'package:catch_pages/reviews/write_review_controller.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a bottom sheet for creating or editing a review.
///
/// Pass [existingReview] to pre-fill and switch to edit mode.
Future<void> showWriteReviewSheet({
  required BuildContext context,
  required String organizerId,
  required String eventId,
  required UserProfile reviewer,
  Review? existingReview,
}) {
  return showCatchBottomSheet(
    context: context,
    builder: (_) => WriteReviewSheet(
      organizerId: organizerId,
      eventId: eventId,
      reviewer: reviewer,
      existingReview: existingReview,
    ),
  );
}

class WriteReviewSheet extends ConsumerStatefulWidget {
  const WriteReviewSheet({
    super.key,
    required this.organizerId,
    required this.eventId,
    required this.reviewer,
    this.existingReview,
  });

  final String organizerId;
  final String eventId;
  final UserProfile reviewer;
  final Review? existingReview;

  @override
  ConsumerState<WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends ConsumerState<WriteReviewSheet> {
  late int _rating;
  late String _comment;
  bool _didResetMutations = false;

  bool get _isEdit => widget.existingReview != null;

  @override
  void initState() {
    super.initState();
    _rating = widget.existingReview?.rating ?? 0;
    _comment = widget.existingReview?.comment ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didResetMutations) return;
    _didResetMutations = true;
    WriteReviewController.submitMutation.reset(ref);
    WriteReviewController.deleteMutation.reset(ref);
  }

  Future<void> _submit() async {
    if (_rating == 0 || _writePending) return;
    WriteReviewController.deleteMutation.reset(ref);
    try {
      await WriteReviewController.submitMutation.run(ref, (tx) async {
        await tx
            .get(writeReviewControllerProvider.notifier)
            .submit(
              organizerId: widget.organizerId,
              eventId: widget.eventId,
              reviewerUserId: widget.reviewer.uid,
              reviewerName: widget.reviewer.name,
              rating: _rating,
              comment: _comment.trim(),
              existingReview: widget.existingReview,
            );
      });
    } catch (_) {
      // The sheet shows it above its buttons.
    }
  }

  Future<void> _confirmDelete() async {
    if (_writePending) return;
    final review = widget.existingReview;
    if (review == null) return;

    final confirmed = await showConfirmDangerDialog(
      context: context,
      title: context.l10n.reviewsWriteReviewSheetTitleDeleteReview,
      message: context.l10n.reviewsWriteReviewSheetMessageThisRemovesYourReview,
      confirmLabel: context.l10n.sharedActionDelete,
    );
    if (confirmed != true || !mounted || _writePending) return;

    WriteReviewController.submitMutation.reset(ref);
    try {
      await WriteReviewController.deleteMutation.run(ref, (tx) async {
        await tx.get(writeReviewControllerProvider.notifier).delete(review.id);
      });
    } catch (_) {
      // The sheet shows it above its buttons.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final submit = ref.watch(WriteReviewController.submitMutation);
    final delete = ref.watch(WriteReviewController.deleteMutation);
    final failed = submit.hasError
        ? submit
        : delete.hasError
        ? delete
        : null;

    ref.listen(WriteReviewController.submitMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) {
        Navigator.of(context).pop();
      }
    });
    ref.listen(WriteReviewController.deleteMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) {
        Navigator.of(context).pop();
      }
    });

    return PopScope(
      canPop: !submit.isPending && !delete.isPending,
      child: CatchSheet.sections(
        [
          CatchRating.input(
            value: _rating,
            onChanged: (r) => setState(() => _rating = r),
            optionLabelBuilder: (stars) => reviewStarOptionLabel(l10n, stars),
            optionHintBuilder: (stars) => reviewStarOptionHint(l10n, stars),
            optionKeyBuilder: ReviewKeys.ratingStar,
          ),
          CatchFormScope(
            limits: _reviewLimits,
            child: CatchTextField.paragraph(
              key: ReviewKeys.commentField,
              field: _ReviewField.comment,
              label: l10n.reviewsWriteReviewSheetTitleReview,
              example:
                  l10n.reviewsWriteReviewSheetPlaceholderShareYourExperience,
              optional: true,
              value: _comment,
              onChanged: (comment) => setState(() => _comment = comment),
            ),
          ),
        ],
        title: _isEdit
            ? l10n.reviewsWriteReviewSheetTitleEditReview
            : l10n.reviewsWriteReviewSheetTitleWriteAReview,
        primary: CatchDockAction(
          key: ReviewKeys.submitReviewButton,
          label: _isEdit
              ? l10n.reviewsWriteReviewSheetLabelSave
              : l10n.reviewsWriteReviewSheetLabelSubmit,
          onPressed: _rating == 0 ? null : _submit,
          loading: submit.isPending,
        ),
        secondary: !_isEdit
            ? null
            : CatchDockAction(
                key: ReviewKeys.deleteReviewButton,
                label: l10n.reviewsWriteReviewSheetLabelDeleteReview,
                onPressed: _confirmDelete,
                loading: delete.isPending,
                destructive: true,
              ),
        error: failed == null ? null : mutationErrorMessage(failed, l10n: l10n),
      ),
    );
  }

  bool get _writePending =>
      ref.read(WriteReviewController.submitMutation).isPending ||
      ref.read(WriteReviewController.deleteMutation).isPending;
}

enum _ReviewField { rating, comment }

/// The stars are the one thing to give, so the words say they are optional.
final _reviewLimits = <_ReviewField, CatchFieldLimits>{
  _ReviewField.rating: const CatchFieldLimits(required: true),
  _ReviewField.comment: CatchContractConstraints
      .createEventReviewCallablePayloadComment
      .limits
      .whenGiven,
};
