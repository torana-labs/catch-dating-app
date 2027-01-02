part of '../event_success_companion_screen.dart';

@immutable
class EventSuccessFeedbackActionState {
  const EventSuccessFeedbackActionState({this.isSaving = false, this.error});

  final bool isSaving;

  /// Why the answers were not sent.
  final Object? error;
}

class EventSuccessFeedbackForm extends StatefulWidget {
  const EventSuccessFeedbackForm({
    super.key,
    required this.event,
    required this.userProfile,
    required this.actionState,
    required this.onSubmitFeedback,
    this.existingFeedback,
  });

  final Event event;
  final UserProfile userProfile;
  final EventSuccessFeedbackActionState actionState;
  final Future<void> Function(EventSuccessFeedback feedback) onSubmitFeedback;
  final EventSuccessFeedback? existingFeedback;

  @override
  State<EventSuccessFeedbackForm> createState() =>
      _EventSuccessFeedbackFormState();
}

class _EventSuccessFeedbackFormState extends State<EventSuccessFeedbackForm> {
  // Null until the guest picks: nobody's answer is made up for them.
  late int? _welcome = widget.existingFeedback?.welcomeRating;
  late int? _structure = widget.existingFeedback?.structureRating;
  late int _metPeople = widget.existingFeedback?.metNewPeopleCount ?? 0;

  /// The guest pressed Send, so a question without stars says so.
  bool _showsMissing = false;
  late bool _safetyConcern = widget.existingFeedback?.safetyConcern ?? false;
  bool _submitPending = false;
  late String _note = widget.existingFeedback?.privateNote ?? '';

  @override
  Widget build(BuildContext context) {
    final saving = widget.actionState.isSaving || _submitPending;
    final l10n = context.l10n;
    return CompanionStageSurface(
      child: CatchStack(
        children: [
          RatingRow(
            label: l10n.eventSuccessEventSuccessCompanionFeedbackLabelWelcome,
            value: _welcome,
            missing: _showsMissing && _welcome == null,
            onChanged: (value) => setState(() => _welcome = value),
          ),
          RatingRow(
            label: l10n.eventSuccessEventSuccessCompanionFeedbackLabelStructure,
            value: _structure,
            missing: _showsMissing && _structure == null,
            onChanged: (value) => setState(() => _structure = value),
          ),
          CounterRow(
            value: _metPeople,
            onChanged: (value) => setState(() => _metPeople = value),
          ),
          CatchSection(
            children: [
              CatchSettingRow(
                title: l10n
                    .eventSuccessEventSuccessCompanionFeedbackTitleIWantCatchTo,
                support: l10n.companionSafetyConcernSupport,
                value: _safetyConcern,
                onChanged: (value) => setState(() => _safetyConcern = value),
              ),
            ],
          ),
          CatchFormScope(
            limits: _guestNoteLimits,
            child: CatchTextField.paragraph(
              field: _GuestNoteField.feedback,
              label: l10n
                  .eventSuccessEventSuccessCompanionFeedbackTitlePrivateNoteToCatch,
              value: _note,
              onChanged: (note) => setState(() => _note = note),
            ),
          ),
          if (widget.actionState.error case final error?)
            CatchLocalizedErrorBanner(
              error,
              title: context.l10n.companionFeedbackFailed,
              context: AppErrorContext.event,
            ),
          CatchButton(
            label: widget.existingFeedback == null
                ? l10n.eventSuccessEventSuccessCompanionFeedbackLabelSubmitFeedback
                : l10n.eventSuccessEventSuccessCompanionFeedbackLabelUpdateFeedback,
            status: (saving)
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: _submit,
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final welcome = _welcome;
    final structure = _structure;
    if (welcome == null || structure == null) {
      setState(() => _showsMissing = true);
      return;
    }
    setState(() => _submitPending = true);
    try {
      final now = DateTime.now();
      final existing = widget.existingFeedback;
      final feedback = EventSuccessFeedback(
        id:
            existing?.id ??
            eventSuccessFeedbackId(
              eventId: widget.event.id,
              uid: widget.userProfile.uid,
            ),
        eventId: widget.event.id,
        organizerId: widget.event.organizerId,
        uid: widget.userProfile.uid,
        welcomeRating: welcome,
        structureRating: structure,
        metNewPeopleCount: _metPeople,
        safetyConcern: _safetyConcern,
        privateNote: _note.trim().isEmpty ? null : _note.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      // provider-graph: ownership-widget-async-callback:_EventSuccessFeedbackFormState._submit:await:widget.onSubmitFeedback watch CAT156 -- Existing bounded review signal at _EventSuccessFeedbackFormState._submit (await:widget.onSubmitFeedback). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSubmitFeedback(feedback);
    } on Object {
      // The notice over the button says why.
    } finally {
      if (mounted) setState(() => _submitPending = false);
    }
  }
}

/// The notes a guest writes in the companion.
enum _GuestNoteField { wingman, feedback }

final _guestNoteLimits = <_GuestNoteField, CatchFieldLimits>{
  _GuestNoteField.wingman:
      CatchContractConstraints.eventSuccessWingmanRequestDocumentNote.limits,
  _GuestNoteField.feedback:
      CatchContractConstraints.eventSuccessFeedbackDocumentPrivateNote.limits,
};

/// One question of the form, answered with one to five stars.
class RatingRow extends StatelessWidget {
  const RatingRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.missing = false,
  });

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;

  /// Sent without an answer.
  final bool missing;

  @override
  Widget build(BuildContext context) => CatchControlField(
    label: label,
    error: missing ? context.l10n.companionFeedbackMissing : null,
    child: CatchRating.input(
      value: value ?? 0,
      onChanged: onChanged,
      optionLabelBuilder: (stars) =>
          context.l10n.eventSuccessEventSuccessCompanionFeedbackTooltipLabelI(
            label: label,
            i: stars,
          ),
      alignment: MainAxisAlignment.start,
    ),
  );
}

class CounterRow extends StatelessWidget {
  const CounterRow({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStepperField(
      title: l10n.eventSuccessEventSuccessCompanionFeedbackTextPeopleIMet,
      value: value,
      contract: CatchContractConstraints
          .eventSuccessFeedbackDocumentMetNewPeopleCount,
      onChanged: onChanged,
      decreaseSemanticLabel: l10n
          .eventSuccessEventSuccessCompanionFeedbackTooltipDecreasePeopleMet,
      increaseSemanticLabel: l10n
          .eventSuccessEventSuccessCompanionFeedbackTooltipIncreasePeopleMet,
    );
  }
}
