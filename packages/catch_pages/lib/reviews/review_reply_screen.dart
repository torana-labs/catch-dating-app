import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/write_review_controller.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
  /// Created with the reply already given, once the review is read.
  TextEditingController? _reply;

  /// The reply already given, which is not worth keeping.
  String _given = '';
  bool _didReset = false;

  @override
  Map<String, Object?>? get draftValues => switch (_reply?.text) {
    final String text when text != _given => {'text': text},
    _ => null,
  };

  @override
  void restoreDraft(Map<String, Object?> values) => setState(() {
    if (values['text'] case final String text) _reply?.text = text;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    WriteReviewController.responseMutation.reset(ref);
  }

  @override
  void dispose() {
    _reply?.dispose();
    super.dispose();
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
        : _reply ??= TextEditingController(
            text: _given = review.ownerResponse?.message ?? '',
          );
    watchDraft(reply == null ? null : 'review-reply/${widget.reviewId}');
    final message = reply?.text.trim() ?? '';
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
                  primary: CatchDockAction(
                    key: ReviewKeys.submitOwnerResponseButton,
                    label: answered
                        ? l10n.reviewReplySave
                        : l10n.reviewReplyPost,
                    loading: posting.isPending,
                    onPressed: posting.isPending || message.isEmpty
                        ? null
                        : () => unawaited(_post(message)),
                  ),
                ),
          body: review != null && reply != null
              ? CatchPageBody.screen(
                  child: CatchSectionList(
                    emptyStateOmitted: true,
                    children: [
                      if (posting.hasError)
                        CatchNotice.inline(
                          tone: CatchNoticeTone.danger,
                          body: l10n.reviewReplyFailed,
                        ),
                      CatchSection(
                        children: [
                          HostEventReviewRow(
                            name: review.reviewerName,
                            rating: review.rating,
                            comment: review.comment,
                            anonymous: review.isAnonymous,
                            bookedOnCatch: review.source == 'catchEvent',
                          ),
                        ],
                      ),
                      CatchFieldLanes.single(
                        child: CatchField.input(
                          key: ReviewKeys.ownerResponseField,
                          copy: catchFieldCopy(l10n),
                          title: l10n.reviewReplyField,
                          helperText: l10n.reviewReplyNote,
                          contract: CatchContractConstraints
                              .setReviewResponseCallablePayloadMessage,
                          controller: reply,
                          placeholder: l10n
                              .reviewsReviewsSectionPlaceholderThankTheAttendeeOr,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 4,
                          maxLines: 10,
                          states: {if (posting.isPending) WidgetState.disabled},
                          onChanged: (_) {
                            setState(() {});
                            keepDraft();
                          },
                        ),
                      ),
                    ],
                  ),
                )
              : read.hasError
              ? CatchLocalizedErrorState(
                  read.error!,
                  context: AppErrorContext.event,
                  onRetry: () =>
                      ref.invalidate(watchReviewProvider(widget.reviewId)),
                )
              : read.isLoading
              ? const CatchPageBody.screen(
                  child: CatchSkeleton.content(
                    child: CatchSection(
                      children: [
                        HostEventReviewRow(
                          name: CatchSkeleton.samplePersonName,
                          rating: 5,
                          comment:
                              '${CatchSkeleton.sampleDescriptionText} '
                              '${CatchSkeleton.sampleSupportingText}',
                          bookedOnCatch: true,
                        ),
                      ],
                    ),
                  ),
                )
              : CatchEmptyState(
                  title: l10n.reviewReplyGoneTitle,
                  message: l10n.reviewReplyGoneBody,
                ),
        ),
      ),
    );
  }
}
