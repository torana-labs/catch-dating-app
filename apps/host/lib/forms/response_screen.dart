import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_conversion.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/form_payment_labels.dart';
import 'package:catch_host_app/forms/form_payment_sheet.dart';
import 'package:catch_host_app/forms/forms_controller.dart';
import 'package:catch_host_app/forms/host_applications_controller.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/host_response_review_detail.dart';
import 'package:catch_host_app/forms/response_body.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/application_sort_feedback.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/pile_failure_controller.dart';
import 'package:catch_host_app/forms/sort/widgets/pile_choice_row.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One answer, from a form response or an imported application.
///
/// Reads the joined review detail (the response, its application and its
/// payment). Offer a place lets the person in through the existing
/// application review command when they are not in yet and opens the offer;
/// Not now marks the application declined; Add to People runs the
/// response's contact conversion; Message opens WhatsApp or email.
///
/// Opened from Sort, the dock holds the piles instead: choosing one keeps
/// the note, tells nobody and opens the next person in the pile.
class HostResponseScreen extends ConsumerStatefulWidget {
  const HostResponseScreen({
    super.key,
    required this.organizerId,
    required String this.responseId,
    this.returnToOffer = false,
    this.queue,
  }) : applicationId = null;

  const HostResponseScreen.application({
    super.key,
    required this.organizerId,
    required String this.applicationId,
    this.returnToOffer = false,
    this.queue,
  }) : responseId = null;

  final String organizerId;
  final String? responseId;
  final String? applicationId;

  /// Opened from an offer to add the person to People; the primary action
  /// goes back to that offer.
  final bool returnToOffer;

  /// The filtered list this answer was opened from; Previous answer and
  /// Next answer step through it. Null hides them.
  final HostResponsesQueue? queue;

  @override
  ConsumerState<HostResponseScreen> createState() => _HostResponseScreenState();
}

class _HostResponseScreenState extends ConsumerState<HostResponseScreen> {
  String _note = '';
  int? _noteRevision;

  /// Why the last try to message them or to step on went nowhere.
  String? _failure;

  /// The file that did not open at the last try, by its address.
  String? _fileFailure;

  /// The review being saved is Not now, not the main button's.
  bool _declining = false;

  /// A step is opening the next answer; a second tap waits for it.
  bool _stepping = false;

  HostResponseReviewKey get _key => (
    organizerId: widget.organizerId,
    responseId: widget.responseId,
    applicationId: widget.applicationId,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = catchAsyncStateFromAsyncValue(
      ref.watch(hostResponseReviewDetailProvider(_key)),
    );
    final detail = value.value;
    final application = detail?.application;
    final review = ref.watch(hostFormReviewMutation(_reviewKey(detail)));
    final conversion = ref.watch(
      hostFormConversionMutation(_conversionKey(detail)),
    );
    final busy = review.isPending || conversion.isPending;
    final unsaved = review.hasError
        ? review
        : conversion.hasError
        ? conversion
        : null;
    final queue = widget.queue;
    final unmoved = queue?.sortTab == null
        ? null
        : ref.watch(hostPileFailureControllerProvider(queue!.request));
    final failure =
        _failure ??
        (unmoved != null && unmoved.ids.contains(application?.applicationId)
            ? hostPileFailureText(l10n, unmoved.error)
            : null) ??
        (unsaved == null
            ? null
            : mutationErrorMessage(
                unsaved,
                l10n: l10n,
                context: AppErrorContext.applications,
              ));
    if (application != null && _noteRevision != application.revision) {
      _noteRevision = application.revision;
      _note = application.reviewNote ?? '';
    }
    final state = detail == null ? null : _state(l10n, detail);
    final primary = state?.primary;
    final sort = queue?.sortTab == null
        ? null
        : ref.watch(hostApplicationSortControllerProvider(queue!.request));
    final sorting =
        sort != null &&
        application != null &&
        detail!.canReview &&
        _waiting.contains(application.reviewStatus);
    final notice = failure == null
        ? null
        : CatchNotice.inline(body: failure, tone: CatchNoticeTone.danger);
    final body = HostResponseBody(
      data: state != null
          ? CatchData.ready(state)
          : value.hasError
          ? catchDataFailed(
              context,
              value.error!,
              failed: l10n.hostFormsResponseLoadFailed,
              errorContext: AppErrorContext.formResponses,
              onRetry: _retry,
            )
          : const CatchData.loading(),
      note: _note,
      onNote: (note) => setState(() => _note = note),
      failure: sorting || primary != null ? null : failure,
      onOpenFile: _openFile,
      onMembership: detail == null
          ? null
          : (action) => _decideMembership(detail, action),
      onOpenPayment: switch (detail?.response?.payment) {
        final payment? => () => showCatchBottomSheet<void>(
          context: context,
          builder: (sheetContext) => HostFormPaymentSheet(
            payment: payment,
            onOpenResponse: null,
            onCopy: (text) async {
              // provider-graph: ownership-widget-async:_HostResponseScreenState.build:await:clipboardControllerProvider.copyText watch CAT156 -- Copies a payment's number through the platform's clipboard controller and says so. Nothing is kept.
              await ref.read(clipboardControllerProvider).copyText(text);
              if (sheetContext.mounted) {
                showCatchNotice(
                  sheetContext,
                  sheetContext.l10n.hostOnboardingDoneCopied,
                );
              }
            },
          ),
        ),
        null => null,
      },
    );
    final neighbours = queue == null
        ? (previous: false, next: false)
        : _neighbours(queue);
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostFormsResponseTitle,
          kicker: sorting && queue!.sortTab == HostPileFilter.toSort
              ? l10n.hostSortLeft(count: sort.count(HostPileFilter.toSort))
              : null,
          back: CatchTopBarBack(label: l10n.hostFormsBack),
          actions: [
            if (queue != null) ...[
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-response-previous'),
                icon: CatchIcons.back,
                tooltip: l10n.hostFormsResponsePrevious,
                onPressed: !busy && neighbours.previous
                    ? () => _step(queue, -1)
                    : null,
              ),
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-response-next'),
                icon: CatchIcons.forward,
                tooltip: l10n.hostFormsResponseNext,
                onPressed: !busy && neighbours.next
                    ? () => _step(queue, 1)
                    : null,
              ),
            ],
          ],
          action: CatchTopBarAction(
            label: l10n.hostFormsResponseMessage,
            onPressed: (state?.canMessage ?? false) && detail != null
                ? () => _message(detail)
                : null,
          ),
        ),
        body: body,
        dock: sorting
            ? CatchDock.custom(
                header: notice,
                child: HostPileChoiceRow(
                  pile: sort.moves.containsKey(application.applicationId)
                      ? sort.moves[application.applicationId]
                      : application.pile,
                  onMove: _stepping
                      ? null
                      : (pile) => _sort(queue!, application, pile),
                ),
              )
            : detail == null || primary == null
            ? null
            : CatchDock(
                header: notice,
                primary: CatchDockAction(
                  label: switch (primary) {
                    HostResponsePrimary.offer => l10n.hostFormsResponseOffer,
                    HostResponsePrimary.addToPeople =>
                      l10n.hostFormsResponseAddToPeople,
                    HostResponsePrimary.continueOffer =>
                      l10n.hostFormsResponseContinueOffer,
                  },
                  loading:
                      conversion.isPending || review.isPending && !_declining,
                  onPressed: () {
                    if (!busy) unawaited(_primary(primary, detail));
                  },
                ),
                secondary: (state?.canDecline ?? false)
                    ? CatchDockAction(
                        label: l10n.hostFormsReviewNotNow,
                        loading: review.isPending && _declining,
                        onPressed: () {
                          if (busy) return;
                          unawaited(
                            _review(
                              detail.application!,
                              HostApplicationReviewStatus.declined,
                            ),
                          );
                        },
                      )
                    : null,
              ),
      ),
    );
  }

  /// Whether the list has an answer before and after this one (or more to
  /// load after the last loaded one).
  ({bool previous, bool next}) _neighbours(HostResponsesQueue queue) {
    final page = queue.sortTab == null
        ? catchAsyncStateFromAsyncValue(
            ref.watch(hostFormResponsesControllerProvider(queue.request)),
          ).value
        : null;
    final entries = switch (queue.sortTab) {
      final tab? =>
        ref
            .watch(hostApplicationSortControllerProvider(queue.request))
            .inTab(tab),
      null => page?.inboxEntries,
    };
    if (entries == null) return (previous: false, next: false);
    final more = page?.canLoadMore ?? false;
    final next = queue.targetIndex(entries, 1);
    return (
      previous: queue.targetIndex(entries, -1, hasMore: more) >= 0,
      next: next >= 0 && (next < entries.length || more),
    );
  }

  /// Opens the answer [direction] steps away in place of this one, loading
  /// further pages (at most ten) when it is past the last loaded answer.
  Future<void> _step(HostResponsesQueue queue, int direction) async {
    if (_stepping) return;
    if (queue.sortTab case final tab?) {
      final entries = ref
          .read(hostApplicationSortControllerProvider(queue.request))
          .inTab(tab);
      final target = queue.targetIndex(entries, direction, hasMore: false);
      if (target >= 0 && target < entries.length) {
        _openStep(queue, entries, target);
      }
      return;
    }
    _stepping = true;
    try {
      final provider = hostFormResponsesControllerProvider(queue.request);
      // provider-graph: ownership-widget-async:_HostResponseScreenState._step:await:hostFormResponsesControllerProvider.future watch CAT156 -- Waits for the list this answer came from, which its controller owns, to open the next answer in place of this one. The screen keeps only why that failed.
      var page = await ref.read(provider.future);
      var target = queue.targetIndex(
        page.inboxEntries,
        direction,
        hasMore: page.canLoadMore,
      );
      for (
        var pages = 0;
        target >= page.inboxEntries.length && page.canLoadMore && pages < 10;
        pages++
      ) {
        // provider-graph: ownership-widget-async:_HostResponseScreenState._step:await:hostFormResponsesControllerProvider.loadMore watch CAT156 -- The list's controller owns its pages and their error. Next only asks it for more, at most ten times, and reads what it holds.
        await ref.read(provider.notifier).loadMore();
        final loaded = ref.read(provider).asData?.value;
        if (loaded == null) break;
        page = loaded;
        if (page.loadMoreError != null) break;
        target = queue.targetIndex(
          page.inboxEntries,
          direction,
          hasMore: page.canLoadMore,
        );
      }
      if (!mounted || target < 0 || target >= page.inboxEntries.length) {
        return;
      }
      _openStep(queue, page.inboxEntries, target);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _failure = appErrorMessage(
            error,
            l10n: context.l10n,
            context: AppErrorContext.formResponses,
          ),
        );
      }
    } finally {
      _stepping = false;
    }
  }

  /// Opens the answer at [target] in place of this one.
  void _openStep(
    HostResponsesQueue queue,
    List<HostFormInboxEntry> entries,
    int target,
  ) {
    final entry = entries[target];
    final next = HostResponsesQueue(
      request: queue.request,
      entryId: entry.entryId,
      index: target,
      sortTab: queue.sortTab,
    );
    if (entry.application case final application?) {
      context.pushReplacementNamed(
        Routes.hostApplicationDetailScreen.name,
        pathParameters: {'applicationId': application.applicationId},
        queryParameters: {'organizerId': widget.organizerId},
        extra: next,
      );
    } else if (entry.response case final response?) {
      context.pushReplacementNamed(
        Routes.hostFormResponseDetailScreen.name,
        pathParameters: {'responseId': response.responseId},
        queryParameters: {'organizerId': widget.organizerId},
        extra: next,
      );
    }
  }

  /// Puts this person in [pile] with the note as it reads now, then opens
  /// the next one in the pile they came from, or goes back when it is empty.
  Future<void> _sort(
    HostResponsesQueue queue,
    HostApplicationDetail application,
    HostApplicationPile pile,
  ) async {
    final note = _note.trim();
    final changed = note != (application.reviewNote ?? '');
    setState(() => _stepping = true);
    final saved = moveHostApplications(
      context,
      request: queue.request,
      piles: {application.applicationId: pile},
      notes: {
        if (changed)
          application.applicationId: (
            text: note,
            expectedRevision: application.revision,
          ),
      },
      name: application.applicantDisplayName,
    );
    // A typed note could be refused, so it waits; a plain move does not.
    if (changed && !await saved || !mounted) {
      if (mounted) setState(() => _stepping = false);
      return;
    }
    setState(() => _stepping = false);
    final left = ref
        .read(hostApplicationSortControllerProvider(queue.request))
        .inTab(queue.sortTab!);
    final target = queue.targetIndex(left, 1, hasMore: false);
    if (left.isEmpty) {
      hostWorkspaceBack(context);
    } else if (target < left.length) {
      _openStep(queue, left, target);
    } else {
      _openStep(queue, left, left.length - 1);
    }
  }

  static const _waiting = {
    HostApplicationReviewStatus.submitted,
    HostApplicationReviewStatus.inReview,
  };

  HostResponseState _state(
    AppLocalizations l10n,
    HostResponseReviewDetail detail,
  ) {
    final response = detail.response;
    final application = detail.application;
    final identity = response?.response.identity;
    final email = identity?.email ?? application?.outreach.email;
    final phone = identity?.phoneE164 ?? application?.outreach.phoneE164;
    final payment = response?.payment;
    final converted =
        response?.response.conversionKinds.contains(
          HostFormConversionKind.crmContact,
        ) ??
        false;
    final HostResponsePrimary? primary;
    if (detail.revoked) {
      primary = null;
    } else if (widget.returnToOffer &&
        (detail.canOfferEvent || detail.contactId != null)) {
      primary = HostResponsePrimary.continueOffer;
    } else if (detail.canChooseEvent &&
        (detail.contactId != null || detail.canReview)) {
      primary = HostResponsePrimary.offer;
    } else if (application == null &&
        response != null &&
        detail.canConvert &&
        !converted) {
      primary = HostResponsePrimary.addToPeople;
    } else {
      primary = null;
    }
    return HostResponseState(
      name: detail.displayName,
      sent: switch (response?.response) {
        final response? => context.l10n.hostFormsResponseKicker(
          form: response.formTitle,
          ago: hostFormAgo(context.l10n, response.submittedAt, DateTime.now()),
        ),
        null => null,
      },
      review: application?.reviewStatus,
      withdrawn: detail.withdrawn,
      facts: [?response?.response.sourceLabel, ?email, ?phone],
      answers: response != null
          ? [
              for (final answer in response.answers)
                HostResponseAnswer(
                  question: answer.label,
                  answer: answer.assetDownloads.isNotEmpty
                      ? answer.assetDownloads
                            .map((file) => file.fileName)
                            .join(', ')
                      : hostFormAnswerText(answer.answer),
                  files: answer.assetDownloads,
                ),
            ]
          : [
              for (final answer
                  in application?.answers ?? const <HostApplicationAnswer>[])
                HostResponseAnswer(
                  question: answer.questionLabel,
                  answer: hostFormAnswerText(
                    <Object?>[
                      answer.value.textValue,
                      answer.value.numberValue,
                      answer.value.booleanValue,
                      answer.value.dateValue,
                      ...answer.value.optionValues,
                    ].nonNulls.toList(),
                  ),
                ),
            ],
      payment: payment == null
          ? null
          : l10n.hostFormsResponsePaymentLine(
              amount: hostFormPaymentAmountText(
                payment.amountPaise,
                currencyCode: payment.currency,
              ),
              status: hostFormPaymentStatusText(l10n, payment.status),
            ),
      membership: switch (detail.communityMembership) {
        null => null,
        final current => HostResponseMembership(
          state: current.state,
          action: detail.canRevokeMembership
              ? HostCommunityMembershipAction.revoke
              : detail.canGrantMembership
              ? HostCommunityMembershipAction.grant
              : null,
          needsApproval:
              !current.isMember &&
              application?.reviewStatus != HostApplicationReviewStatus.approved,
        ),
      },
      showNote: detail.canReview,
      primary: primary,
      canDecline:
          detail.canReview &&
          application!.reviewStatus != HostApplicationReviewStatus.declined,
      canMessage: email != null || phone != null,
      fileFailure: _fileFailure,
    );
  }

  /// Restarts every read after a failure, the application listener too.
  void _retry() {
    final applicationId =
        widget.applicationId ??
        ref
            .read(hostResponseReviewDetailProvider(_key))
            .asData
            ?.value
            .application
            ?.applicationId;
    if (applicationId != null) {
      ref.invalidate(
        hostApplicationDetailProvider(widget.organizerId, applicationId),
      );
    }
    _reload();
  }

  /// Rereads the response after a write. The application is a listener on
  /// its read model, so a review or membership decision reaches it without
  /// a reread.
  void _reload() {
    final detail = ref
        .read(hostResponseReviewDetailProvider(_key))
        .asData
        ?.value;
    final responseId =
        widget.responseId ?? detail?.response?.response.responseId;
    if (widget.applicationId case final applicationId?) {
      ref.invalidate(
        hostApplicationDetailProvider(widget.organizerId, applicationId),
      );
    }
    if (responseId != null) {
      ref.invalidate(
        hostFormResponseDetailProvider(
          organizerId: widget.organizerId,
          responseId: responseId,
        ),
      );
    }
    ref.invalidate(hostFormResponsesControllerProvider);
  }

  Future<void> _primary(
    HostResponsePrimary primary,
    HostResponseReviewDetail detail,
  ) async {
    switch (primary) {
      case HostResponsePrimary.continueOffer:
        hostWorkspaceBack(
          context,
          fallback: context.namedLocation(
            Routes.hostResponseOfferScreen.name,
            pathParameters: {
              'responseId': detail.response!.response.responseId,
            },
            queryParameters: {'organizerId': widget.organizerId},
          ),
        );
      case HostResponsePrimary.addToPeople:
        await _addToPeople(detail.response!);
      case HostResponsePrimary.offer:
        final application = detail.application;
        if (application != null &&
            application.reviewStatus != HostApplicationReviewStatus.approved) {
          final approved = await _review(
            application,
            HostApplicationReviewStatus.approved,
          );
          if (!approved || !mounted) return;
        }
        final response = detail.response?.response;
        if (response == null) return;
        await context.pushNamed<void>(
          Routes.hostResponseOfferScreen.name,
          pathParameters: {'responseId': response.responseId},
          queryParameters: {
            'organizerId': widget.organizerId,
            'recipientLabel': ?detail.displayName,
          },
        );
        if (mounted) _reload();
    }
  }

  Future<bool> _review(
    HostApplicationDetail application,
    HostApplicationReviewStatus status,
  ) async {
    final note = _note;
    setState(() {
      _failure = null;
      _declining = status == HostApplicationReviewStatus.declined;
    });
    try {
      await hostFormReviewMutation(application.applicationId).run(
        ref,
        (tx) => tx
            .get(hostApplicationsControllerProvider)
            .reviewApplication(
              organizerId: widget.organizerId,
              applicationId: application.applicationId,
              expectedRevision: application.revision,
              reviewStatus: status,
              reviewNote: note,
            ),
      );
      _reload();
      if (mounted) {
        showCatchNotice(context, context.l10n.hostFormsResponseReviewed);
      }
      return true;
    } on Object {
      // The dock says why until the next try.
      return false;
    }
  }

  /// Asks why, then grants or revokes the applicant's community membership.
  Future<void> _decideMembership(
    HostResponseReviewDetail detail,
    HostCommunityMembershipAction action,
  ) async {
    final application = detail.application;
    final membership = detail.communityMembership;
    if (application == null ||
        membership == null ||
        // The sheet was swiped away while this saved.
        ref
            .read(hostFormMembershipMutation(application.applicationId))
            .isPending) {
      return;
    }
    final l10n = context.l10n;
    final grant = action == HostCommunityMembershipAction.grant;
    await showCatchBottomSheet<String>(
      context: context,
      builder: (_) => HostPeopleTextSheet(
        title: grant
            ? l10n.hostFormsMembershipGrantTitle
            : l10n.hostFormsMembershipRevokeTitle,
        fieldTitle: l10n.hostFormsMembershipReason,
        placeholder: l10n.hostFormsMembershipReasonPlaceholder,
        saveLabel: grant
            ? l10n.hostFormsMembershipGrant
            : l10n.hostFormsMembershipRevokeSave,
        maxLength: 2000,
        lines: 3,
        onSave: (reason) async {
          await hostFormMembershipMutation(application.applicationId).run(
            ref,
            (tx) => tx
                .get(hostApplicationsControllerProvider)
                .decideCommunityMembership(
                  organizerId: widget.organizerId,
                  application: application,
                  membership: membership,
                  action: action,
                  reason: reason,
                  requestId:
                      'membership_${DateTime.now().microsecondsSinceEpoch}',
                ),
          );
          // Said even when the sheet was swiped away meanwhile.
          if (!mounted) return;
          _reload();
          showCatchNotice(
            context,
            grant
                ? l10n.hostFormsMembershipGranted
                : l10n.hostFormsMembershipRevokedNotice,
          );
        },
      ),
    );
  }

  Future<void> _addToPeople(HostFormResponseDetail response) async {
    final responseId = response.response.responseId;
    final blocked = context.l10n.hostFormsResponseAddBlocked;
    setState(() => _failure = null);
    try {
      await hostFormConversionMutation(responseId).run(ref, (tx) async {
        final controller = tx.get(hostFormsControllerProvider);
        final preview = await controller.previewConversion(
          organizerId: widget.organizerId,
          responseId: responseId,
          kind: HostFormConversionKind.crmContact,
        );
        if (!preview.allowed) {
          throw StateError(preview.warnings.firstOrNull ?? blocked);
        }
        await controller.convertResponse(
          organizerId: widget.organizerId,
          responseId: responseId,
          kind: HostFormConversionKind.crmContact,
          requestId: 'conversion_${DateTime.now().microsecondsSinceEpoch}',
        );
      });
      _reload();
      if (mounted) {
        showCatchNotice(context, context.l10n.hostFormsResponseAdded);
      }
    } on Object {
      // The dock says why until the next try.
    }
  }

  /// The review mutation key of this answer: its application.
  String? _reviewKey(HostResponseReviewDetail? detail) =>
      detail?.application?.applicationId ?? widget.applicationId;

  /// The conversion mutation key of this answer: its response.
  String? _conversionKey(HostResponseReviewDetail? detail) =>
      detail?.response?.response.responseId ?? widget.responseId;

  Future<void> _message(HostResponseReviewDetail detail) async {
    final identity = detail.response?.response.identity;
    final phone = identity?.phoneE164 ?? detail.application?.outreach.phoneE164;
    final email = identity?.email ?? detail.application?.outreach.email;
    final links = ref.read(externalLinkControllerProvider);
    final digits = phone?.replaceAll(RegExp(r'[^0-9]'), '');
    setState(() => _failure = null);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_HostResponseScreenState._message:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opens WhatsApp through the platform's link controller. The screen keeps only that it did not open, said until the next try.
      // provider-graph: ownership-widget-async:_HostResponseScreenState._message:await:externalLinkControllerProvider.open watch CAT156 -- Opens the mail app through the platform's link controller. The screen keeps only that it did not open, said until the next try.
      opened = digits != null && digits.isNotEmpty
          ? await links.openExternal(Uri.https('wa.me', '/$digits'))
          : email != null &&
                await links.open(Uri(scheme: 'mailto', path: email));
    } on Object {
      opened = false;
    }
    if (!opened && mounted) {
      setState(() => _failure = context.l10n.hostFormsResponseMessageFailed);
    }
  }

  Future<void> _openFile(HostFormAssetDownload file) async {
    setState(() => _fileFailure = null);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_HostResponseScreenState._openFile:await:externalLinkControllerProvider.open watch CAT156 -- Opens one sent file through the platform's link controller. The screen keeps only which file did not open, said over its row until the next try.
      opened = await ref
          .read(externalLinkControllerProvider)
          .open(Uri.parse(file.downloadUrl));
    } on Object {
      opened = false;
    }
    if (!opened && mounted) setState(() => _fileFailure = file.downloadUrl);
  }
}
