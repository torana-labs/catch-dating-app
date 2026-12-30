import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_detail_body.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_host_app/forms/forms_controller.dart';
import 'package:catch_host_app/forms/host_applications_controller.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One form: whether it is taking answers, its funnel, the answers waiting
/// for the host and what happens when the host lets someone in.
///
/// Reads the form editor (summary and questions) bound to the signed-in
/// manager, the published version's analytics, the unreviewed answers and,
/// on a form nobody reviews, the newest answer. Results opens each
/// question's answers counted and Payments the form's fee payments.
/// Let in commits the existing application review command; Publish the
/// editor's publish command; Settings opens the form's settings view.
class HostFormScreen extends ConsumerStatefulWidget {
  const HostFormScreen({
    super.key,
    required this.organizerId,
    required this.formId,
    this.now,
  });

  final String organizerId;
  final String formId;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  ConsumerState<HostFormScreen> createState() => _HostFormScreenState();
}

class _HostFormScreenState extends ConsumerState<HostFormScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actor = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = actor.isSettledData ? actor.value : null;
    final editorProvider = hostFormEditorControllerProvider(
      widget.organizerId,
      widget.formId,
    );
    final editorValue = catchAsyncStateFromAsyncValue(
      ref.watch(editorProvider),
    );
    final notifier = ref.read(editorProvider.notifier);
    // A refresh may keep the last account's editor; only the bound one shows.
    final editor = editorValue.isSettledData && notifier.editorBoundTo(uid)
        ? editorValue.value
        : null;
    final form = editor?.editor.form;
    final versionId = form?.activeVersionId;
    final analyticsProvider = versionId == null
        ? null
        : hostFormAnalyticsProvider(
            organizerId: widget.organizerId,
            formId: widget.formId,
            versionId: versionId,
          );
    final analytics = analyticsProvider == null
        ? null
        : catchAsyncStateFromAsyncValue(ref.watch(analyticsProvider));
    final waitingValue = uid == null || form == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(hostFormResponsesControllerProvider(_waiting(uid))),
          );
    final reviewed = form?.purpose == HostFormPurpose.application;
    final latest = uid == null || form == null || reviewed || versionId == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(hostFormResponsesControllerProvider(_latest(uid))),
          );
    final lettingIn = <String>{};
    var letInFailed = false;
    for (final entry
        in waitingValue?.value?.inboxEntries ?? const <HostFormInboxEntry>[]) {
      final id = entry.application?.applicationId;
      if (id == null) continue;
      final review = ref.watch(hostFormReviewMutation(id));
      if (review.isPending) lettingIn.add(id);
      if (review.hasError) letInFailed = true;
    }
    final state = editor == null
        ? const HostFormState.loading()
        : HostFormState(
            status: HostFormStatus.content,
            form: editor.editor.form,
            questionLabels: [
              for (final section in editor.editor.definition.sections)
                for (final question in section.questions)
                  if (question.label.trim().isNotEmpty) question.label.trim(),
            ],
            analytics: analytics?.value,
            analyticsPending:
                analytics != null &&
                analytics.value == null &&
                analytics.error == null,
            analyticsFailed:
                analytics?.value == null && analytics?.error != null,
            waiting: [
              for (final entry
                  in waitingValue?.value?.inboxEntries ??
                      const <HostFormInboxEntry>[])
                if (entry.application?.reviewStatus ==
                    HostApplicationReviewStatus.submitted)
                  entry,
            ],
            waitingPending:
                waitingValue?.value == null && waitingValue?.error == null,
            waitingFailed:
                waitingValue?.value == null && waitingValue?.error != null,
            lettingIn: lettingIn,
            letInFailed: letInFailed,
            busy: editor.operationInProgress,
            versionLine: versionId == null
                ? null
                : l10n.hostAudienceFormVersionContext(
                    purpose: hostFormKindLabel(
                      l10n,
                      editor.editor.form.purpose,
                    ),
                    version: editor.editor.form.publishedVersion,
                  ),
            latest: latest?.value?.inboxEntries.firstOrNull,
            latestFailed: latest?.value == null && latest?.error != null,
          );
    final failure = editorValue.error ?? (uid == null ? actor.error : null);
    final body = failure != null && editor == null
        ? CatchLocalizedErrorState(
            failure,
            title: l10n.loadFailedThisForm,
            context: AppErrorContext.forms,
            // The editor follows the account, so it reads again with it.
            onRetry: uid == null
                ? () => ref.invalidate(uidProvider)
                : notifier.reload,
          )
        : HostFormDetailBody(
            state: state,
            now: widget.now ?? DateTime.now(),
            onOpenResponse: _openResponse,
            onLetIn: (entry) => _letIn(uid, entry),
            onSeeAll: () => _openForm(view: 'responses'),
            onChangeConsequences: () => context.pushNamed(
              Routes.hostFormAutomationsScreen.name,
              pathParameters: {'formId': widget.formId},
              queryParameters: {'organizerId': widget.organizerId},
            ),
            onShare: () => context.pushNamed(
              Routes.hostFormShareScreen.name,
              pathParameters: {'formId': widget.formId},
              queryParameters: {'organizerId': widget.organizerId},
            ),
            onEditQuestions: () => _openForm(view: 'questions'),
            onPublish: _publish,
            onRetryAnalytics: () {
              if (analyticsProvider != null) ref.invalidate(analyticsProvider);
            },
            onRetryWaiting: () {
              if (uid == null) return;
              ref
                  .read(
                    hostFormResponsesControllerProvider(_waiting(uid)).notifier,
                  )
                  .retry();
            },
            onRetryLatest: () {
              if (uid == null) return;
              ref
                  .read(
                    hostFormResponsesControllerProvider(_latest(uid)).notifier,
                  )
                  .retry();
            },
            onResults: versionId == null
                ? null
                : () => context.pushNamed(
                    Routes.hostFormAnalyticsScreen.name,
                    pathParameters: {'formId': widget.formId},
                    queryParameters: {'organizerId': widget.organizerId},
                  ),
            onPayments: form == null ? null : () => _openForm(view: 'payments'),
          );
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: form?.title ?? l10n.hostFormsFormTitle,
          kicker: form == null ? null : l10n.hostFormsFormTitle,
          back: CatchTopBarBack(label: l10n.hostFormsBack),
          action: CatchTopBarAction(
            label: l10n.hostFormsSettings,
            onPressed: form == null ? null : () => _openForm(view: 'settings'),
          ),
        ),
        body: body,
      ),
    );
  }

  HostFormResponseListRequest _waiting(String uid) =>
      HostFormResponseListRequest(
        organizerId: widget.organizerId,
        accountUid: uid,
        formId: widget.formId,
        includeApplications: true,
        reviewStatus: HostApplicationReviewStatus.submitted,
      );

  /// The newest submitted answer, for a form nobody reviews.
  HostFormResponseListRequest _latest(String uid) =>
      HostFormResponseListRequest(
        organizerId: widget.organizerId,
        accountUid: uid,
        formId: widget.formId,
        includeApplications: true,
        statuses: const {HostFormResponseStatus.submitted},
        limit: 1,
      );

  void _openForm({required String view}) => context.pushNamed(
    Routes.hostFormBuilderScreen.name,
    pathParameters: {'formId': widget.formId},
    queryParameters: {'organizerId': widget.organizerId, 'view': view},
  );

  void _openResponse(HostFormInboxEntry entry) {
    if (entry.application case final application?) {
      context.pushNamed(
        Routes.hostApplicationDetailScreen.name,
        pathParameters: {'applicationId': application.applicationId},
        queryParameters: {'organizerId': widget.organizerId},
      );
    } else if (entry.response case final response?) {
      context.pushNamed(
        Routes.hostFormResponseDetailScreen.name,
        pathParameters: {'responseId': response.responseId},
        queryParameters: {'organizerId': widget.organizerId},
      );
    }
  }

  Future<void> _letIn(String? uid, HostFormInboxEntry entry) async {
    final application = entry.application;
    if (uid == null || application == null) return;
    try {
      await hostFormReviewMutation(application.applicationId).run(
        ref,
        (tx) => tx
            .get(hostApplicationsControllerProvider)
            .reviewApplication(
              organizerId: widget.organizerId,
              applicationId: application.applicationId,
              expectedRevision: application.revision,
              reviewStatus: HostApplicationReviewStatus.approved,
            ),
      );
      if (mounted) {
        showCatchNotice(context, context.l10n.hostFormsLetInDone);
      }
    } on Object catch (error) {
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.applications,
        );
      }
    }
  }

  Future<void> _publish() async {
    final notifier = ref.read(
      hostFormEditorControllerProvider(
        widget.organizerId,
        widget.formId,
      ).notifier,
    );
    final published = await notifier.publish();
    if (!mounted) return;
    if (published) {
      showCatchNotice(context, context.l10n.hostFormsPublished);
      return;
    }
    final error = ref
        .read(
          hostFormEditorControllerProvider(widget.organizerId, widget.formId),
        )
        .asData
        ?.value
        .error;
    showCatchNoticeError(
      context,
      error ?? StateError(context.l10n.hostFormsPublishBlocked),
      errorContext: AppErrorContext.forms,
    );
  }
}
