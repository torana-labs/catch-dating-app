import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/write_review_controller.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the screen where a host answers [review], or changes their answer.
Future<void> openReviewReply(BuildContext context, Review review) =>
    context.pushNamed<void>(
      Routes.reviewReplyScreen.name,
      pathParameters: {'reviewId': review.id},
    );

/// Answering a guest's review: what they wrote, then the reply, which shows
/// with the review on the organizer's page. It closes once the reply is
/// saved; a refusal keeps what was typed.
class ReviewReplyScreen extends ConsumerStatefulWidget {
  const ReviewReplyScreen({super.key, required this.reviewId});

  final String reviewId;

  @override
  ConsumerState<ReviewReplyScreen> createState() => _ReviewReplyScreenState();
}

class _ReviewReplyScreenState extends ConsumerState<ReviewReplyScreen>
    with FormDraftKeeping {
  /// Starts as the reply already given, once the review is read.
  String? _reply;

  /// The reply already given, which is not worth keeping.
  String _given = '';
  bool _didReset = false;

  @override
  Map<String, Object?>? get draftValues => switch (_reply) {
    final String text when text != _given => {'text': text},
    _ => null,
  };

  @override
  void restoreDraft(Map<String, Object?> values) => setState(() {
    if (values['text'] case final String text) _reply = text;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    WriteReviewController.responseMutation.reset(ref);
  }

  Future<void> _post(String message) async {
    final drop = dropDraft;
    try {
      await WriteReviewController.responseMutation.run(
        ref,
        (tx) => tx
            .get(writeReviewControllerProvider.notifier)
            .setOwnerResponse(reviewId: widget.reviewId, message: message),
      );
      await drop();
    } on Object {
      // The banner says it did not post.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(watchReviewProvider(widget.reviewId)),
    );
    final review = read.value;
    final eventId = review?.eventId;
    final event = eventId == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchEventProvider(eventId)),
          ).value;
    final posting = ref.watch(WriteReviewController.responseMutation);
    ref.listen(WriteReviewController.responseMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        CatchWorkspaceBackScope.finish(context);
      }
    });
    final reply = review == null
        ? null
        : _reply ??= _given = review.ownerResponse?.message ?? '';
    watchDraft(reply == null ? null : 'review-reply/${widget.reviewId}');
    final message = reply?.trim() ?? '';
    final answered = review?.ownerResponse != null;
    // Leaving while the reply is on its way would hide whether it posted.
    return PopScope(
      canPop: !posting.isPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('review-reply-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
            kicker: event?.title,
            title: answered ? l10n.reviewReplyEditTitle : l10n.reviewReplyTitle,
          ),
          dock: reply == null
              ? null
              : CatchDock(
                  header: !posting.hasError
                      ? null
                      : CatchNotice.inline(
                          tone: CatchNoticeTone.danger,
                          body: l10n.reviewReplyFailed,
                        ),
                  primary: CatchDockAction(
                    key: ReviewKeys.submitOwnerResponseButton,
                    label: answered
                        ? l10n.reviewReplySave
                        : l10n.reviewReplyPost,
                    loading: posting.isPending,
                    onPressed: message.isEmpty
                        ? null
                        : () => unawaited(_post(message)),
                  ),
                ),
          body: CatchFormScope(
            limits: _replyLimits,
            child: CatchDataBody<(Review, String)>(
              data: review != null && reply != null
                  ? CatchData.ready((review, reply))
                  : read.hasError
                  ? catchDataFailed(
                      context,
                      read.error!,
                      failed: l10n.reviewReplyNotLoaded,
                      errorContext: AppErrorContext.event,
                      onRetry: () =>
                          ref.invalidate(watchReviewProvider(widget.reviewId)),
                    )
                  : read.isLoading
                  ? const CatchData.loading()
                  : CatchData.empty(
                      CatchEmptyState(
                        icon: CatchIcons.noResults,
                        title: l10n.reviewReplyGoneTitle,
                        message: l10n.reviewReplyGoneBody,
                        actions: [
                          CatchButton(
                            label: l10n.sharedActionGoBack,
                            onPressed: () =>
                                CatchWorkspaceBackScope.finish(context),
                          ),
                        ],
                      ),
                    ),
              lane: CatchPageBodySize.reading,
              sample: (_sampleReview, ''),
              lane: CatchPageBodySize.reading,
              sectionsBuilder: (shown) => [
                CatchSection(
                  children: [
                    HostEventReviewRow(
                      name: shown.$1.reviewerName,
                      rating: shown.$1.rating,
                      comment: shown.$1.comment,
                      anonymous: shown.$1.isAnonymous,
                      bookedOnCatch: shown.$1.source == 'catchEvent',
                    ),
                  ],
                ),
                CatchTextField.paragraph(
                  key: ReviewKeys.ownerResponseField,
                  field: _ReplyField.message,
                  label: l10n.reviewReplyField,
                  help: l10n.reviewReplyNote,
                  example:
                      l10n.reviewsReviewsSectionPlaceholderThankTheAttendeeOr,
                  lines: 4,
                  value: shown.$2,
                  onChanged: (text) {
                    setState(() => _reply = text);
                    keepDraft();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A made-up review of the usual shape, loaded as grey shapes.
final _sampleReview = Review(
  id: '',
  organizerId: '',
  reviewerUserId: '',
  reviewerName: CatchSkeleton.samplePersonName,
  rating: 5,
  comment:
      '${CatchSkeleton.sampleDescriptionText} '
      '${CatchSkeleton.sampleSupportingText}',
  createdAt: DateTime(2027),
  updatedAt: DateTime(2027),
);

enum _ReplyField { message }

final _replyLimits = <_ReplyField, CatchFieldLimits>{
  _ReplyField.message:
      CatchContractConstraints.setReviewResponseCallablePayloadMessage.limits,
};
