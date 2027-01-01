import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_logic.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/form_settings_logic_sheet.dart';
import 'package:catch_host_app/forms/form_settings_payment_section.dart';
import 'package:catch_host_app/forms/form_target_field.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _FormField {
  title,
  description,
  activityKind,
  responseLimit,
  closedMessage,
  consentCopy,
  consentVersion,
  retentionCopy,
  completionTitle,
  completionMessage,
  completionButton,
  completionUrl,
}

final _formLimits = <Object, CatchFieldLimits>{
  _FormField.title:
      CatchContractConstraints.organizerFormDraftDocumentDefinitionTitle.limits,
  _FormField.description: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionDescription
      .limits
      .whenGiven,
  _FormField.activityKind: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionAppearanceActivityKind
      .limits
      .whenGiven,
  _FormField.responseLimit: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionAvailabilityResponseLimit
      .limits
      .whenGiven,
  _FormField.closedMessage: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionAvailabilityClosedMessage
      .limits
      .whenGiven,
  _FormField.consentCopy: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionConsentConsentCopy
      .limits,
  _FormField.consentVersion: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionConsentConsentVersion
      .limits,
  _FormField.retentionCopy: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionConsentRetentionCopy
      .limits,
  _FormField.completionTitle: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionCompletionTitle
      .limits,
  _FormField.completionMessage: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionCompletionMessage
      .limits
      .whenGiven,
  // The form can't be published while its button has no words or no address.
  _FormField.completionButton: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionCompletionActionLabel
      .limits
      .needed,
  _FormField.completionUrl: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionCompletionActionUrl
      .limits
      .needed,
};

/// Form settings in reading order: what stops it saving, then its details
/// with who can answer and who it is for, WhatsApp updates, the fee,
/// personalising, the look, when it is open, consent, what people see after
/// sending and the logic rules.
///
/// Every edit goes straight to the draft through [editor], which saves it a
/// moment later.
class HostFormSettingsBody extends StatelessWidget {
  const HostFormSettingsBody({
    super.key,
    required this.organizerId,
    required this.accountId,
    required this.state,
    required this.editor,
    this.showNotice = true,
  });

  final String organizerId;

  /// The signed-in manager the editor is bound to; null hides who the form is
  /// for until the account is known.
  final String? accountId;

  /// Null while the form is read.
  final HostFormEditorState? state;
  final HostFormEditorController editor;

  /// False while the dock says what went wrong with a press on its button.
  final bool showNotice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = this.state;
    return CatchFormScope(
      limits: _formLimits,
      child: CatchDataBody<HostFormDefinition>(
        lane: CatchPageBodySize.reading,
        data: switch (state) {
          null => const CatchData.loading(),
          final state => CatchData.ready(state.editor.definition),
        },
        sample: hostFormPreviewSample,
        sectionsBuilder: (definition) {
          final phoneVerified =
              definition.identityPolicy == HostFormIdentityPolicy.phoneVerified;
          return [
            if (state != null &&
                showNotice &&
                HostFormSettingsNotice.isNeeded(state))
              HostFormSettingsNotice(state: state, editor: editor),
            CatchSection(
              title: l10n.hostAudienceFormDetails,
              children: [
                CatchTextField(
                  key: const ValueKey<String>('form-title'),
                  field: _FormField.title,
                  label: l10n.hostFormTitleLabel,
                  value: definition.title,
                  error: hostFormMissing(l10n, definition.title),
                  onChanged: (value) => editor.updateMetadata(title: value),
                ),
                CatchTextField.paragraph(
                  key: const ValueKey<String>('form-description'),
                  field: _FormField.description,
                  label: l10n.hostFormDescriptionLabel,
                  value: definition.description ?? '',
                  optional: true,
                  onChanged: (value) => editor.updateMetadata(
                    description: value,
                    clearDescription: value.trim().isEmpty,
                  ),
                ),
                CatchChoiceField<HostFormPurpose>(
                  label: l10n.hostFormPurposeLabel,
                  value: definition.purpose,
                  options: [
                    for (final value in HostFormPurpose.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: hostFormPurposeLabel(context, value),
                      ),
                  ],
                  onChanged: (value) => editor.updateMetadata(purpose: value),
                ),
                if ((accountId, state) case (final accountId?, final state?))
                  HostFormTargetField(
                    organizerId: organizerId,
                    accountId: accountId,
                    definition: definition,
                    editor: editor,
                    hasPublishedVersion:
                        state.editor.form.activeVersionId != null,
                  ),
                CatchChoiceField<HostFormIdentityPolicy>(
                  label: l10n.hostFormIdentityLabel,
                  help:
                      '${hostFormBuilderIdentityConsequence(context, definition.identityPolicy)}. '
                      '${l10n.hostFormConsequenceNoMessagingPermission}',
                  value: definition.identityPolicy,
                  options: [
                    for (final value in HostFormIdentityPolicy.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: hostFormIdentityLabel(context, value),
                      ),
                  ],
                  onChanged: (value) =>
                      editor.updateMetadata(identityPolicy: value),
                ),
              ],
            ),
            HostFormMessagingSection(definition: definition, editor: editor),
            HostFormSettingsPaymentSection(
              organizerId: organizerId,
              definition: definition,
              onChanged: editor.updatePayment,
            ),
            CatchSection(
              title: l10n.eventProfilePersonalize,
              children: [
                CatchSettingRow(
                  title: l10n.eventProfileQuestionAudience,
                  value: definition.eventProfileEnabled,
                  contractExemption:
                      'The versioned event profile policy gates attendee fields.',
                  onChanged: phoneVerified || definition.eventProfileEnabled
                      ? editor.updateEventProfileEnabled
                      : null,
                ),
              ],
            ),
            CatchSection(
              title: l10n.hostFormAppearance,
              children: [
                CatchChoiceField<HostFormAppearancePreset>(
                  label: l10n.hostFormAppearancePreset,
                  value: definition.appearancePreset,
                  options: [
                    for (final value in HostFormAppearancePreset.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: hostFormAppearanceLabel(context, value),
                      ),
                  ],
                  onChanged: (value) =>
                      editor.updateMetadata(appearancePreset: value),
                ),
                if (definition.appearancePreset ==
                    HostFormAppearancePreset.activity)
                  CatchTextField(
                    key: const ValueKey<String>('form-activity'),
                    field: _FormField.activityKind,
                    label: l10n.hostFormActivityKind,
                    value: definition.activityKind ?? '',
                    optional: true,
                    onChanged: (value) => editor.updateMetadata(
                      activityKind: value,
                      clearActivityKind: value.trim().isEmpty,
                    ),
                  ),
              ],
            ),
            HostFormAvailabilitySection(definition: definition, editor: editor),
            CatchSection(
              title: l10n.hostFormConsent,
              children: [
                CatchTextField.paragraph(
                  key: const ValueKey<String>('form-consent'),
                  field: _FormField.consentCopy,
                  label: l10n.hostFormConsentCopy,
                  value: definition.consentCopy,
                  error: hostFormMissing(l10n, definition.consentCopy),
                  onChanged: (value) =>
                      editor.updateMetadata(consentCopy: value),
                ),
                CatchTextField(
                  key: const ValueKey<String>('form-consent-version'),
                  field: _FormField.consentVersion,
                  label: l10n.hostFormConsentVersion,
                  value: definition.consentVersion,
                  error: hostFormMissing(l10n, definition.consentVersion),
                  onChanged: (value) =>
                      editor.updateMetadata(consentVersion: value),
                ),
                CatchTextField.paragraph(
                  key: const ValueKey<String>('form-retention'),
                  field: _FormField.retentionCopy,
                  label: l10n.hostFormRetentionCopy,
                  value: definition.retentionCopy,
                  error: hostFormMissing(l10n, definition.retentionCopy),
                  onChanged: (value) =>
                      editor.updateMetadata(retentionCopy: value),
                ),
              ],
            ),
            HostFormCompletionSection(definition: definition, editor: editor),
            HostFormLogicSection(definition: definition, editor: editor),
          ];
        },
      ),
    );
  }
}

/// The save conflict, a failed save and the draft's validation issues,
/// each with what the host can do about it.
class HostFormSettingsNotice extends StatelessWidget {
  const HostFormSettingsNotice({
    super.key,
    required this.state,
    required this.editor,
  });

  /// Whether there is anything to say: a draft that is not saved, or one that
  /// can't be published yet.
  static bool isNeeded(HostFormEditorState state) =>
      state.saveState == HostFormSaveState.conflict ||
      state.saveState == HostFormSaveState.failed ||
      state.editor.validationIssues.isNotEmpty;

  final HostFormEditorState state;
  final HostFormEditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final issues = state.editor.validationIssues;
    final notices = [
      if (state.saveState == HostFormSaveState.conflict)
        HostFormConflictNotice(onReload: editor.reload)
      else if (state.saveState == HostFormSaveState.failed)
        CatchNotice.inline(
          key: const ValueKey<String>('host-form-settings-save-failed'),
          title: l10n.hostFormSaveFailed,
          body: appErrorMessage(
            state.error ?? StateError(l10n.hostFormSaveFailed),
            l10n: l10n,
            context: AppErrorContext.forms,
          ),
          tone: CatchNoticeTone.danger,
          actions: [
            CatchNoticeAction(
              label: l10n.hostFormRetrySave,
              onPressed: () => unawaited(editor.saveNow()),
            ),
          ],
        ),
      if (issues.isNotEmpty)
        CatchNotice.inline(
          key: const ValueKey<String>('host-form-settings-validation'),
          title: l10n.hostFormValidationTitle(count: issues.length),
          body: issues.first.message,
          tone: state.hasBlockingValidationErrors
              ? CatchNoticeTone.danger
              : CatchNoticeTone.warning,
        ),
    ];
    return CatchStack(children: notices);
  }
}

/// The form changed somewhere else, with the way to read it again.
class HostFormConflictNotice extends StatelessWidget {
  const HostFormConflictNotice({super.key, required this.onReload});

  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    key: const ValueKey<String>('host-form-conflict'),
    title: context.l10n.hostFormConflictTitle,
    body: context.l10n.hostFormConflictBody,
    tone: CatchNoticeTone.warning,
    actions: [
      CatchNoticeAction(
        label: context.l10n.hostFormReload,
        onPressed: onReload,
      ),
    ],
  );
}

/// The WhatsApp updates the form offers; the organizer and Catch choices
/// need a verified phone, and a purpose form sets its own.
class HostFormMessagingSection extends StatelessWidget {
  const HostFormMessagingSection({
    super.key,
    required this.definition,
    required this.editor,
  });

  final HostFormDefinition definition;
  final HostFormEditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final phoneVerified =
        definition.identityPolicy == HostFormIdentityPolicy.phoneVerified;
    return CatchSection(
      title: l10n.hostFormMessagingTitle,
      footer: CatchText(
        definition.usesPurposeMessaging
            ? l10n.hostFormMessagingPurposeHelp
            : phoneVerified
            ? l10n.hostFormMessagingHelp
            : l10n.hostFormMessagingPhoneRequired,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        if (!definition.usesPurposeMessaging) ...[
          CatchSettingRow(
            title: l10n.hostFormMessagingOrganizer,
            value: definition.offersOrganizerWhatsapp,
            contract: CatchContractConstraints
                .organizerFormDraftDocumentDefinitionMessagingConsentOrganizerWhatsapp,
            onChanged: phoneVerified || definition.offersOrganizerWhatsapp
                ? (value) =>
                      editor.updateMessagingConsent(organizerWhatsapp: value)
                : null,
          ),
          CatchSettingRow(
            title: l10n.hostFormMessagingCatch,
            value: definition.offersCatchWhatsapp,
            contract: CatchContractConstraints
                .organizerFormDraftDocumentDefinitionMessagingConsentCatchWhatsapp,
            onChanged: phoneVerified || definition.offersCatchWhatsapp
                ? (value) => editor.updateMessagingConsent(catchWhatsapp: value)
                : null,
          ),
        ],
        CatchSettingRow(
          title: l10n.hostFormMessagingOperations,
          value: definition.offersOrganizerOperationsWhatsapp,
          contract: CatchContractConstraints
              .organizerFormDraftDocumentDefinitionMessagingConsentOrganizerOperationsWhatsapp,
          onChanged: (value) =>
              editor.updateMessagingConsent(organizerOperationsWhatsapp: value),
        ),
        CatchSettingRow(
          title: l10n.hostFormMessagingFuture,
          value: definition.offersOrganizerMarketingWhatsapp,
          contract: CatchContractConstraints
              .organizerFormDraftDocumentDefinitionMessagingConsentOrganizerMarketingWhatsapp,
          onChanged: (value) =>
              editor.updateMessagingConsent(organizerMarketingWhatsapp: value),
        ),
        CatchSettingRow(
          title: l10n.hostFormMessagingCatchFuture,
          value: definition.offersCatchMarketingWhatsapp,
          contract: CatchContractConstraints
              .organizerFormDraftDocumentDefinitionMessagingConsentCatchMarketingWhatsapp,
          onChanged: (value) =>
              editor.updateMessagingConsent(catchMarketingWhatsapp: value),
        ),
      ],
    );
  }
}

/// When the form opens and closes, how many answers it takes and what it
/// says once it is closed.
class HostFormAvailabilitySection extends StatelessWidget {
  const HostFormAvailabilitySection({
    super.key,
    required this.definition,
    required this.editor,
  });

  final HostFormDefinition definition;
  final HostFormEditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = DateTime.now();
    return CatchSection(
      title: l10n.hostFormAvailability,
      children: [
        CatchDateField(
          key: const ValueKey<String>('host-form-settings-opens'),
          label: l10n.hostFormOpensAt,
          help: definition.opensAt == null ? l10n.hostFormOpensAny : null,
          optional: true,
          value: definition.opensAt?.toLocal(),
          opensOn: now,
          first: DateTime(now.year - 1),
          last: DateTime(now.year + 10, 12, 31),
          onChanged: (day) =>
              editor.updateMetadata(opensAt: day?.toUtc(), setOpensAt: true),
        ),
        CatchDateField(
          key: const ValueKey<String>('host-form-settings-closes'),
          label: l10n.hostFormClosesAt,
          help: definition.closesAt == null ? l10n.hostFormClosesAny : null,
          optional: true,
          value: definition.closesAt?.toLocal(),
          opensOn: now,
          first: DateTime(now.year - 1),
          last: DateTime(now.year + 10, 12, 31),
          // The form stays open to the end of the day.
          onChanged: (day) => editor.updateMetadata(
            closesAt: day == null
                ? null
                : DateTime(
                    day.year,
                    day.month,
                    day.day,
                    23,
                    59,
                    59,
                    999,
                  ).toUtc(),
            setClosesAt: true,
          ),
        ),
        CatchNumberField(
          key: const ValueKey<String>('form-limit'),
          field: _FormField.responseLimit,
          label: l10n.hostFormResponseLimit,
          value: definition.responseLimit,
          optional: true,
          onChanged: (value) => editor.updateMetadata(
            responseLimit: value?.toInt(),
            setResponseLimit: true,
          ),
        ),
        CatchTextField.paragraph(
          key: const ValueKey<String>('form-closed'),
          field: _FormField.closedMessage,
          label: l10n.hostFormClosedMessage,
          value: definition.closedMessage ?? '',
          optional: true,
          onChanged: (value) => editor.updateMetadata(
            closedMessage: value,
            clearClosedMessage: value.trim().isEmpty,
          ),
        ),
      ],
    );
  }
}

/// What people see after they send the form, and the button it offers.
class HostFormCompletionSection extends StatelessWidget {
  const HostFormCompletionSection({
    super.key,
    required this.definition,
    required this.editor,
  });

  final HostFormDefinition definition;
  final HostFormEditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostAudienceAfterSubmission,
      children: [
        CatchTextField(
          key: const ValueKey<String>('form-completion'),
          field: _FormField.completionTitle,
          label: l10n.hostFormCompletionTitleLabel,
          value: definition.completionTitle,
          error: hostFormMissing(l10n, definition.completionTitle),
          onChanged: (value) => editor.updateMetadata(completionTitle: value),
        ),
        CatchTextField.paragraph(
          key: const ValueKey<String>('form-completion-message'),
          field: _FormField.completionMessage,
          label: l10n.hostFormCompletionMessageLabel,
          value: definition.completionMessage ?? '',
          optional: true,
          onChanged: (value) => editor.updateMetadata(
            completionMessage: value,
            clearCompletionMessage: value.trim().isEmpty,
          ),
        ),
        CatchChoiceField<HostFormCompletionAction>(
          label: l10n.hostFormCompletionActionLabel,
          value: definition.completionAction,
          options: [
            for (final value in HostFormCompletionAction.values)
              CatchSelectionMenuItem(
                value: value,
                label: hostFormCompletionActionLabel(context, value),
              ),
          ],
          onChanged: (value) => editor.updateMetadata(
            completionAction: value,
            clearCompletionActionLabel: value == HostFormCompletionAction.none,
            clearCompletionActionUrl:
                value != HostFormCompletionAction.externalUrl,
          ),
        ),
        if (definition.completionAction != HostFormCompletionAction.none)
          CatchTextField(
            key: const ValueKey<String>('form-completion-label'),
            field: _FormField.completionButton,
            label: l10n.hostFormCompletionButtonLabel,
            value: definition.completionActionLabel ?? '',
            onChanged: (value) => editor.updateMetadata(
              completionActionLabel: value,
              clearCompletionActionLabel: value.trim().isEmpty,
            ),
          ),
        if (definition.completionAction == HostFormCompletionAction.externalUrl)
          CatchTextField(
            key: const ValueKey<String>('form-completion-url'),
            field: _FormField.completionUrl,
            label: l10n.hostFormCompletionUrl,
            mode: CatchTextFieldMode.web,
            value: definition.completionActionUrl ?? '',
            error: definition.completionLinkFits
                ? null
                : l10n.hostsEventDefaultsInvalidReusablePage,
            onChanged: (value) => editor.updateMetadata(
              completionActionUrl: value.trim(),
              clearCompletionActionUrl: value.trim().isEmpty,
            ),
          ),
      ],
    );
  }
}

/// The form's logic rules, each opening to read and remove it, and Add rule.
class HostFormLogicSection extends StatelessWidget {
  const HostFormLogicSection({
    super.key,
    required this.definition,
    required this.editor,
  });

  final HostFormDefinition definition;
  final HostFormEditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasQuestions = definition.sections.any(
      (section) => section.questions.isNotEmpty,
    );
    return CatchSection(
      title: l10n.hostFormLogic,
      action: CatchSectionAction(
        label: l10n.hostFormAddRule,
        onPressed: hasQuestions
            ? () => unawaited(
                showHostFormLogicRuleSheet(
                  context,
                  definition: definition,
                  editor: editor,
                ),
              )
            : null,
      ),
      children: [
        CatchText(
          l10n.hostFormLogicHelp,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        for (final (index, rule) in definition.logicRules.indexed)
          CatchLinkRow(
            key: ValueKey<String>('host-form-logic-rule-${rule.ruleId}'),
            title: hostFormLogicRuleSummary(context, definition, rule),
            onTap: () => unawaited(_openRule(context, index, rule)),
          ),
      ],
    );
  }

  Future<void> _openRule(
    BuildContext context,
    int index,
    HostFormLogicRule rule,
  ) => showCatchBottomSheet<void>(
    context: context,
    builder: (sheetContext) => HostFormLogicRuleFactsSheet(
      definition: definition,
      rule: rule,
      onRemove: () {
        Navigator.of(sheetContext).pop();
        editor.removeLogicRule(index);
      },
    ),
  );
}
