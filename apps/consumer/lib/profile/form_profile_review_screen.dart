import 'dart:convert';
import 'dart:math';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/profile/form_profile_photo_field.dart';
import 'package:catch_consumer_app/profile/form_profiles_controller.dart';
import 'package:catch_consumer_app/profile/widgets/form_profile_value_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/form_profile_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The review of one form sent to an organiser: the guest picks which
/// answers to use for their own profile and which to keep on that
/// organiser's private card, confirms, and saves from the dock.
class FormProfileReviewScreen extends ConsumerWidget {
  const FormProfileReviewScreen({super.key, required this.responseId});
  final String responseId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mutation = ref.watch(FormProfileClaimController.saveMutation);
    final identity = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = identity.isSettledData ? identity.value : null;
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: context.l10n.formProfileReviewTitle,
      back: CatchTopBarBack(label: context.l10n.youBack),
    );
    final value = catchAsyncStateFromAsyncValue(
      ref.watch(formProfileReviewProvider(responseId)),
    );
    void reload() => ref.invalidate(formProfileReviewProvider(responseId));
    final review = value.isSettledData ? value.value : null;
    final error = value.retrying ? null : value.error;
    final Widget screen;
    if (review == null && error != null) {
      screen = CatchScreen(
        topBar: topBar,
        body: CatchLocalizedErrorState(
          error,
          context: AppErrorContext.profile,
          onRetry: reload,
        ),
      );
    } else if (review == null) {
      // A reload shows placeholders again rather than a stale review.
      screen = CatchScreen(
        topBar: topBar,
        body: const CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          children: [FormProfileReviewSkeleton()],
        ),
      );
    } else {
      screen = FormProfileReviewPageBody(
        key: ValueKey(
          '$uid:${review.responseId}:${review.profileRevision}:${review.intakeRevision}',
        ),
        review: review,
        busy: mutation.isPending,
        error: failedMutationError(mutation),
        onEdit: () {
          if (mutation.hasError) {
            FormProfileClaimController.saveMutation.reset(ref);
          }
        },
        onReload: reload,
        onSave: (request) {
          if (uid == null) return;
          FormProfileClaimController.saveMutation.run(ref, (tx) async {
            await tx
                .get(formProfileClaimControllerProvider.notifier)
                .save(uid, request);
            if (context.mounted && ref.read(uidProvider).asData?.value == uid) {
              showCatchNotice(context, context.l10n.formProfileSaved);
            }
          }).ignore();
        },
      );
    }
    return PopScope(
      canPop: !mutation.isPending,
      child: AbsorbPointer(
        absorbing: mutation.isPending,
        child: CatchRoot(child: screen),
      ),
    );
  }
}

/// A review still loading: the identity rows as placeholders.
class FormProfileReviewSkeleton extends StatelessWidget {
  const FormProfileReviewSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchSection(
        title: l10n.formProfileBasicsTitle,
        children: [
          for (final label in [
            l10n.formProfileDisplayName,
            l10n.formProfileBirthDate,
            l10n.formProfileGender,
          ])
            CatchIndexRow(
              title: label,
              subtitle: label,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
        ],
      ),
    );
  }
}

/// The review form as a whole screen, so the dock can validate and save it.
class FormProfileReviewPageBody extends StatefulWidget {
  const FormProfileReviewPageBody({
    super.key,
    required this.review,
    required this.onSave,
    required this.onReload,
    this.onEdit,
    this.error,
    this.busy = false,
  });
  final FormProfileReview review;
  final ValueChanged<ClaimParticipantFormProfileCallableRequest> onSave;
  final VoidCallback onReload;

  /// An answer or a choice changed.
  final VoidCallback? onEdit;

  /// Why the last save did not go through; it stands over Save.
  final Object? error;
  final bool busy;
  @override
  State<FormProfileReviewPageBody> createState() =>
      _FormProfileReviewPageBodyState();
}

class _FormProfileReviewPageBodyState extends State<FormProfileReviewPageBody> {
  final _form = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  late final FormProfileDraft _draft;
  String? _requestId;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    _draft = FormProfileDraft(widget.review);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed(VoidCallback change) {
    setState(() {
      change();
      _requestId = null;
      _draft.confirmed = false;
    });
    widget.onEdit?.call();
  }

  void _select(FormProfileField field, bool keep) => _changed(() {
    _draft.select(field, keep);
    final key = field.definition?.privateProfilePath ?? field.canonicalFieldId;
    if (_controllers[key] case final controller?) {
      controller.text =
          '${key == 'linkedinUrl' ? _draft.linkedinUrl ?? '' : _draft.profile[key] ?? ''}';
    }
  });

  void _save() {
    final valid = _form.currentState!.validate();
    setState(() => _showErrors = !valid);
    if (!valid) return;
    // Retain the key on retry. Any edit starts a new payload-bound request.
    _requestId ??= base64Url.encode(
      List.generate(24, (_) => Random.secure().nextInt(256)),
    );
    widget.onSave(_draft.request(_requestId!));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final core = widget.review.fields.where(
      (f) => f.destination == FormProfileDestination.catchProfile,
    );
    final card = widget.review.fields.where(
      (f) => f.destination == FormProfileDestination.organizerCard,
    );
    return CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: l10n.formProfileReviewTitle,
        back: CatchTopBarBack(label: l10n.youBack),
      ),
      dock: CatchDock(
        header: switch (widget.error) {
          final error? => CatchLocalizedErrorBanner(
            error,
            context: AppErrorContext.profile,
          ),
          null => null,
        },
        primary: CatchDockAction(
          key: const ValueKey<String>('save-form-profile'),
          label: l10n.formProfileSave,
          loading: widget.busy,
          onPressed: !_draft.confirmed || widget.busy ? null : _save,
        ),
        secondary: CatchDockAction(
          label: l10n.formProfileReload,
          onPressed: widget.busy ? null : widget.onReload,
        ),
        footer: _draft.confirmed
            ? null
            : CatchText(
                l10n.formProfileSaveHint,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
                align: TextAlign.center,
              ),
      ),
      body: Form(
        key: _form,
        child: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          children: [
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchText(
                  widget.review.organizerName ??
                      l10n.formProfilesOrganizerFallback,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
                CatchText(
                  widget.review.formTitle,
                  variant: CatchTextVariant.displaySm,
                ),
                CatchText(
                  l10n.formProfileReviewDescription,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
            if (core.isNotEmpty)
              CatchSection(
                title: l10n.formProfileCoreTitle,
                children: [
                  for (final field in core)
                    if (field.isProfilePhoto && _draft.canUse(field))
                      FormProfilePhotoField(
                        responseId: widget.review.responseId,
                        field: field,
                        selected: _draft.selected.contains(field.questionId),
                        busy: widget.busy,
                        onChanged: (value) => _select(field, value),
                      )
                    else if (_draft.canUse(field))
                      // An answer and its editor are one thing, with no line
                      // between them.
                      CatchStack(
                        gap: CatchStackGap.none,
                        children: [
                          CatchField.toggle(
                            copy: catchFieldCopy(l10n),
                            key: ValueKey('use-${field.questionId}'),
                            title: field.label,
                            body: _answer(field),
                            helperText: l10n.formProfileUseAnswer,
                            titleMaxLines: 3,
                            bodyMaxLines: 12,
                            contractExemption:
                                'Explicit selection is validated against the owned immutable form proposal.',
                            value: _draft.selected.contains(field.questionId),
                            onChanged: widget.busy
                                ? null
                                : (value) => _select(field, value),
                          ),
                          if (_draft.selected.contains(field.questionId) &&
                              !FormProfileDraft.requiredKeys.contains(
                                field.definition?.privateProfilePath,
                              ))
                            for (final key in [
                              field.definition?.privateProfilePath ??
                                  field.canonicalFieldId!,
                            ])
                              FormProfileValueField(
                                fieldKey: key,
                                label: field.label,
                                draft: _draft,
                                controller: _controllerFor(key),
                                onChanged: (value) => _edit(key, value),
                              ),
                        ],
                      )
                    else
                      CatchText(
                        field.isVerifiedPhone
                            ? l10n.formProfilePhoneAuthority
                            : l10n.formProfileUnsupported,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                ],
              ),
            CatchSection(
              title: l10n.formProfileBasicsTitle,
              // Fields have edges of their own, so no lines stand between them.
              children: [
                CatchStack(
                  gap: CatchStackGap.g16,
                  children: [
                    CatchText(
                      l10n.formProfileBasicsDescription,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                    for (final entry in {
                      'displayName': l10n.formProfileDisplayName,
                      'dateOfBirth': l10n.formProfileBirthDate,
                      'gender': l10n.formProfileGender,
                    }.entries)
                      FormProfileValueField(
                        fieldKey: entry.key,
                        label: entry.value,
                        draft: _draft,
                        controller: _controllerFor(entry.key),
                        onChanged: (value) => _edit(entry.key, value),
                      ),
                  ],
                ),
              ],
            ),
            if (card.isNotEmpty)
              CatchSection(
                title: l10n.formProfileCardTitle,
                children: [
                  CatchText(
                    l10n.formProfileCardDescription,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  for (final field in card)
                    CatchField.toggle(
                      copy: catchFieldCopy(l10n),
                      key: ValueKey('keep-${field.questionId}'),
                      title: field.label,
                      body: _answer(field),
                      helperText: l10n.formProfileKeepAnswer,
                      titleMaxLines: 3,
                      bodyMaxLines: 16,
                      contractExemption:
                          'Card selection is constrained by the source proposal on the server.',
                      value: _draft.selected.contains(field.questionId),
                      onChanged: widget.busy
                          ? null
                          : (value) => _select(field, value),
                    ),
                ],
              ),
            CatchSection(
              children: [
                CatchText(
                  l10n.formProfileConfirmationBody,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                CatchField.toggle(
                  copy: catchFieldCopy(l10n),
                  key: const ValueKey('confirm-form-profile'),
                  title: l10n.formProfileConfirmation,
                  titleMaxLines: 3,
                  bodyMaxLines: 12,
                  contractExemption:
                      'Review acknowledgement gates an explicit participant claim; not messaging consent.',
                  value: _draft.confirmed,
                  onChanged: widget.busy
                      ? null
                      : (value) => setState(() => _draft.confirmed = value),
                ),
              ],
            ),
            if (_showErrors)
              CatchNotice.inline(
                key: const ValueKey<String>('form-profile-invalid'),
                body: l10n.formProfileInvalid,
                tone: CatchNoticeTone.danger,
              ),
          ],
        ),
      ),
    );
  }

  String _answer(FormProfileField field) => field.answerText(
    yes: context.l10n.formProfileYes,
    no: context.l10n.formProfileNo,
    empty: context.l10n.formProfileEmptyAnswer,
    attachment: context.l10n.formProfileAttachment,
  );

  TextEditingController _controllerFor(String key) => _controllers.putIfAbsent(
    key,
    () => TextEditingController(
      text:
          '${key == 'linkedinUrl' ? _draft.linkedinUrl ?? '' : _draft.profile[key] ?? ''}',
    ),
  );

  void _edit(String key, Object? value) => _changed(() {
    if (key == 'linkedinUrl') {
      _draft.linkedinUrl = value as String?;
    } else {
      _draft.edit(key, value);
    }
  });
}
