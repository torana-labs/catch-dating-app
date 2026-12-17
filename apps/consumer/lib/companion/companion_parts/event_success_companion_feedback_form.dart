part of '../event_success_companion_screen.dart';

@immutable
class EventSuccessFeedbackActionState {
  const EventSuccessFeedbackActionState({this.isSaving = false});

  final bool isSaving;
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
  late int _welcome = widget.existingFeedback?.welcomeRating ?? 4;
  late int _structure = widget.existingFeedback?.structureRating ?? 4;
  late int _metPeople = widget.existingFeedback?.metNewPeopleCount ?? 2;
  late bool _safetyConcern = widget.existingFeedback?.safetyConcern ?? false;
  bool _submitPending = false;
  late final TextEditingController _noteController = TextEditingController(
    text: widget.existingFeedback?.privateNote ?? '',
  );

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saving = widget.actionState.isSaving || _submitPending;
    final l10n = context.l10n;
    return CompanionStageSurface(
      child: CatchStack(
        children: [
          CatchStack(
            gap: CatchStackGap.g6,
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                align: CatchStackAlign.center,
                children: [
                  Expanded(
                    child: CatchText(
                      widget.existingFeedback == null
                          ? l10n.eventSuccessEventSuccessCompanionFeedbackTextHowDidItFeel
                          : l10n.eventSuccessEventSuccessCompanionFeedbackTextYourFeedbackIsSaved,
                      variant: CatchTextVariant.displaySm,
                    ),
                  ),
                  CatchPrivacyBadge(
                    copy: catchPrivacyBadgeCopy(l10n),
                    variant: CatchPrivacyBadgeVariant.catchPrivate,
                  ),
                ],
              ),
              CatchText(
                l10n.eventSuccessEventSuccessCompanionFeedbackTextThisIsPrivateFirst,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          RatingRow(
            label: l10n.eventSuccessEventSuccessCompanionFeedbackLabelWelcome,
            value: _welcome,
            onChanged: (value) => setState(() => _welcome = value),
          ),
          RatingRow(
            label: l10n.eventSuccessEventSuccessCompanionFeedbackLabelStructure,
            value: _structure,
            onChanged: (value) => setState(() => _structure = value),
          ),
          CounterRow(
            value: _metPeople,
            onChanged: (value) => setState(() => _metPeople = value),
          ),
          CatchFieldLanes.single(
            child: CatchField.toggle(
              copy: catchFieldCopy(l10n),
              title: l10n
                  .eventSuccessEventSuccessCompanionFeedbackTitleIWantCatchTo,
              contract: CatchContractConstraints
                  .eventSuccessFeedbackDocumentSafetyConcern,
              titleMaxLines: 2,
              value: _safetyConcern,
              onChanged: (value) => setState(() => _safetyConcern = value),
            ),
          ),
          CatchFieldLanes.single(
            child: CatchField.input(
              copy: catchFieldCopy(l10n),
              title: l10n
                  .eventSuccessEventSuccessCompanionFeedbackTitlePrivateNoteToCatch,
              contract: CatchContractConstraints
                  .eventSuccessFeedbackDocumentPrivateNote,
              controller: _noteController,
              maxLines: 3,
            ),
          ),
          CatchButton(
            label: widget.existingFeedback == null
                ? l10n.eventSuccessEventSuccessCompanionFeedbackLabelSubmitFeedback
                : l10n.eventSuccessEventSuccessCompanionFeedbackLabelUpdateFeedback,
            status: (saving)
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: saving ? null : _submit,
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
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
        welcomeRating: _welcome,
        structureRating: _structure,
        metNewPeopleCount: _metPeople,
        safetyConcern: _safetyConcern,
        privateNote: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      // provider-graph: ownership-widget-async-callback:_EventSuccessFeedbackFormState._submit:await:widget.onSubmitFeedback watch CAT156 -- Existing bounded review signal at _EventSuccessFeedbackFormState._submit (await:widget.onSubmitFeedback). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSubmitFeedback(feedback);
    } finally {
      if (mounted) setState(() => _submitPending = false);
    }
  }
}

bool _sameAnswers(List<String>? a, List<String>? b) {
  final normalizedA =
      EventSuccessCompatibilityQuestionnaire.normalizedAnswerIds(a ?? const []);
  final normalizedB =
      EventSuccessCompatibilityQuestionnaire.normalizedAnswerIds(b ?? const []);
  if (normalizedA.length != normalizedB.length) return false;
  for (var i = 0; i < normalizedA.length; i++) {
    if (normalizedA[i] != normalizedB[i]) return false;
  }
  return true;
}

bool _isStrongRotationSignal(String compatibility) =>
    compatibility == 'mutual_interest' ||
    compatibility == 'questionnaire_match';

class RatingRow extends StatelessWidget {
  const RatingRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        Expanded(child: CatchText(label, variant: CatchTextVariant.titleRow)),
        for (var i = 1; i <= 5; i++)
          CatchIconAction.icon(
            icon: CatchIcons.rating,
            variant: CatchIconActionVariant.plain,
            active: i <= value,
            tooltip: context.l10n
                .eventSuccessEventSuccessCompanionFeedbackTooltipLabelI(
                  label: label,
                  i: i,
                ),
            onPressed: () => onChanged(i),
          ),
      ],
    );
  }
}

class CounterRow extends StatelessWidget {
  const CounterRow({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        Expanded(
          child: CatchText(
            l10n.eventSuccessEventSuccessCompanionFeedbackTextPeopleIMet,
            variant: CatchTextVariant.titleRow,
          ),
        ),
        CatchStepper(
          value: value,
          min: 0,
          onChanged: (next) => onChanged(next.toInt()),
          decreaseSemanticLabel: l10n
              .eventSuccessEventSuccessCompanionFeedbackTooltipDecreasePeopleMet,
          increaseSemanticLabel: l10n
              .eventSuccessEventSuccessCompanionFeedbackTooltipIncreasePeopleMet,
          valueLabelBuilder: (next) =>
              l10n.eventSuccessEventSuccessCompanionFeedbackTextValue(
                value: next.toInt(),
              ),
        ),
      ],
    );
  }
}
