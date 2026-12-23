import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/write_review_controller.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the sheet where a host answers a guest's [review], or edits the
/// answer they gave.
Future<void> showReviewResponseSheet({
  required BuildContext context,
  required Review review,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => ReviewResponseSheet(review: review),
  );
}

class ReviewResponseSheet extends ConsumerStatefulWidget {
  const ReviewResponseSheet({super.key, required this.review});

  final Review review;

  @override
  ConsumerState<ReviewResponseSheet> createState() =>
      _ReviewResponseSheetState();
}

class _ReviewResponseSheetState extends ConsumerState<ReviewResponseSheet> {
  late final TextEditingController _messageController;
  bool _didResetMutation = false;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(
      text: widget.review.ownerResponse?.message ?? '',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didResetMutation) return;
    _didResetMutation = true;
    WriteReviewController.responseMutation.reset(ref);
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    try {
      await WriteReviewController.responseMutation.run(ref, (tx) async {
        await tx
            .get(writeReviewControllerProvider.notifier)
            .setOwnerResponse(reviewId: widget.review.id, message: message);
      });
    } catch (_) {
      // Inline CatchBanner owns user-facing error display.
    }
  }

  @override
  Widget build(BuildContext context) {
    final mutation = ref.watch(WriteReviewController.responseMutation);
    final canSubmit = _messageController.text.trim().isNotEmpty;

    ref.listen(WriteReviewController.responseMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) {
        Navigator.of(context).pop();
      }
    });

    return CatchSheet.standard(
      title: widget.review.ownerResponse == null
          ? context.l10n.reviewsReviewsSectionTitleRespondToReview
          : context.l10n.reviewsReviewsSectionTitleEditResponse,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        key: ReviewKeys.submitOwnerResponseButton,
        label: context.l10n.reviewsReviewsSectionLabelSaveResponse,
        onPressed: !canSubmit || mutation.isPending ? null : _submit,
        status: (mutation.isPending)
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CatchFieldLanes.single(
            child: CatchField.input(
              copy: catchFieldCopy(context.l10n),
              key: ReviewKeys.ownerResponseField,
              title: context.l10n.reviewsReviewsSectionTitleResponse,
              contract: CatchContractConstraints
                  .setReviewResponseCallablePayloadMessage,
              controller: _messageController,
              maxLines: 4,
              placeholder: context
                  .l10n
                  .reviewsReviewsSectionPlaceholderThankTheAttendeeOr,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (mutation.hasError) ...[
            gapH12,
            CatchBanner.error(
              message: mutationErrorMessage(mutation, l10n: context.l10n),
            ),
          ],
        ],
      ),
    );
  }
}
