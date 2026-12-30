import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat_profile.dart';
import 'package:catch_pages/chat/event_profile_controller.dart';
import 'package:catch_pages/chat/event_profile_copy.dart';
import 'package:catch_pages/chat/widgets/event_profile_answer_field.dart';
import 'package:catch_pages/chat/widgets/event_profile_photo_field.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Explicit sharing choices for eligible core values and one claimed organizer card.
class EventProfileEditorSection extends StatefulWidget {
  const EventProfileEditorSection({
    super.key,
    required this.state,
    required this.onSave,
    required this.onChooseCard,
    required this.onLoadMore,
    required this.onReload,
    this.photos = const {},
  });
  final EventProfileEditorState state;
  final Map<String, ImageProvider> photos;
  final ValueChanged<EventProfileSelection?> onSave;
  final ValueChanged<String?> onChooseCard;
  final VoidCallback onLoadMore, onReload;
  @override
  State<EventProfileEditorSection> createState() =>
      _EventProfileEditorSectionState();
}

class _EventProfileEditorSectionState extends State<EventProfileEditorSection> {
  late EventProfileDraft _draft;
  @override
  void initState() {
    super.initState();
    _draft = EventProfileDraft(widget.state.settings, widget.state.card);
  }

  @override
  void didUpdateWidget(EventProfileEditorSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state.settings, widget.state.settings) ||
        !identical(oldWidget.state.card, widget.state.card)) {
      final previous = _draft;
      _draft = EventProfileDraft(widget.state.settings, widget.state.card);
      final before = oldWidget.state.settings, after = widget.state.settings;
      if (oldWidget.state.uid == widget.state.uid &&
          before.revision == after.revision &&
          before.profileRevision == after.profileRevision &&
          before.membershipRevision == after.membershipRevision) {
        _draft.firstName = previous.firstName;
        _draft.introduction = previous.introduction;
        _draft.coreFieldIds
          ..clear()
          ..addAll(
            previous.coreFieldIds.intersection(
              after.coreFields.map((f) => f.id).toSet(),
            ),
          );
        _draft.photoId = after.photoIds.contains(previous.photoId)
            ? previous.photoId
            : null;
        if (oldWidget.state.card?.responseId == widget.state.card?.responseId &&
            oldWidget.state.card?.cardRevision ==
                widget.state.card?.cardRevision) {
          _draft.questionIds
            ..clear()
            ..addAll(
              previous.questionIds.intersection(
                eventCardFields(
                  widget.state.card,
                  after.organizerId,
                ).map((f) => f.questionId).toSet(),
              ),
            );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, current = widget.state;
    final fields = eventCardFields(current.card, current.settings.organizerId);
    final disabled = current.busy || !current.settings.canShare;
    final choices = {
      for (final row in current.cards) row.responseId: row.formTitle,
    };
    if (current.card case final card?) {
      choices[card.responseId] = card.formTitle;
    }
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l.eventProfileDisclosure,
              variant: CatchTextVariant.bodyLead,
            ),
            CatchText(
              l.eventProfileReviewAgain,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (!current.settings.canShare)
          CatchNotice.inline(
            key: const ValueKey('event-profile-cannot-share'),
            body: l.eventProfileCannotShare,
            tone: CatchNoticeTone.neutral,
          )
        else ...[
          CatchSection(
            title: l.eventProfilePersonalize,
            children: [
              CatchField.input(
                key: const ValueKey('event-profile-first-name'),
                copy: catchFieldCopy(l),
                title: l.eventProfileFirstName,
                titleMaxLines: 3,
                emptyValueText:
                    l.onboardingNameDobPageStateVisiblecopyFirstName,
                initialValue: _draft.firstName,
                maxLength: 80,
                states: disabled ? const {WidgetState.disabled} : const {},
                labelMode: CatchFieldLabelTextMode.optional,
                contractExemption:
                    'Event-scoped chosen name is capped by the sharing contract.',
                onChanged: disabled
                    ? null
                    : (value) => _draft.firstName = value,
              ),
              CatchField.input(
                key: const ValueKey('event-profile-introduction'),
                copy: catchFieldCopy(l),
                title: l.eventProfileIntroduction,
                titleMaxLines: 3,
                emptyValueText: l.userProfileProfileTabTitleAboutYou,
                initialValue: _draft.introduction,
                maxLength: 500,
                maxLines: 5,
                states: disabled ? const {WidgetState.disabled} : const {},
                labelMode: CatchFieldLabelTextMode.optional,
                contractExemption:
                    'Event-scoped introduction is capped by the sharing contract.',
                onChanged: disabled
                    ? null
                    : (value) => _draft.introduction = value,
              ),
            ],
          ),
          CatchSection(
            title: l.eventProfileCore,
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l.emptyWhatYouShareProfileDetailsTitle,
            ),
            children: [
              for (final field in current.settings.coreFields)
                EventProfileAnswerField.share(
                  label: l.hostFormPersonFieldName(field: field.id),
                  answer: eventProfileValue(context, field),
                  selected: _draft.coreFieldIds.contains(field.id),
                  onChanged: disabled
                      ? null
                      : (value) => setState(() {
                          if (value) {
                            _draft.coreFieldIds.add(field.id);
                          } else {
                            _draft.coreFieldIds.remove(field.id);
                          }
                        }),
                ),
            ],
          ),
          CatchSection(
            title: l.eventProfilePhoto,
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l.emptyWhatYouSharePhotoTitle,
            ),
            children: [
              for (final (index, id) in current.settings.photoIds.indexed)
                if (widget.photos[id] case final image?)
                  EventProfilePhotoField(
                    key: ValueKey(id),
                    image: image,
                    label: l.eventProfilePhotoLabel(number: index + 1),
                    selected: _draft.photoId == id,
                    onChanged: disabled
                        ? null
                        : (value) => setState(
                            () => _draft.photoId = value ? id : null,
                          ),
                  )
                else
                  CatchText(
                    l.eventProfilePhotoUnavailable,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
            ],
          ),
          // With no cards at all the row says so, and how sharing one works
          // can wait until there is one. A card that failed to load, or more
          // cards still to read, is not "none".
          if (current.cardError == null || choices.isNotEmpty)
            CatchSection(
              title: l.eventProfileCard,
              whenEmpty: CatchEmptyReason.fillsItself(
                title: l.emptyWhatYouShareCardTitle,
              ),
              children: [
                if (choices.isNotEmpty || current.nextCursor != null)
                  CatchText(
                    l.eventProfileCardDisclosure,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                if (choices.isNotEmpty)
                  CatchField<String>.select(
                    copy: catchFieldCopy(l),
                    title: l.eventProfileChooseCard,
                    values: ['', ...choices.keys],
                    value: current.card?.responseId ?? '',
                    contractExemption:
                        'Only owned claimed cards from this event organizer can be selected.',
                    itemLabelBuilder: (id) =>
                        id.isEmpty ? l.eventProfileNoCard : choices[id]!,
                    onChanged: disabled
                        ? null
                        : (id) => widget.onChooseCard(id == '' ? null : id),
                  ),
                for (final field in fields)
                  CatchStack(
                    gap: CatchStackGap.none,
                    children: [
                      EventProfileAnswerField.share(
                        label: field.label,
                        answer: field.answerText(
                          yes: l.formProfileYes,
                          no: l.formProfileNo,
                          empty: l.formProfileEmptyAnswer,
                          attachment: l.formProfileAttachment,
                        ),
                        selected: _draft.questionIds.contains(field.questionId),
                        onChanged: disabled
                            ? null
                            : (value) => setState(() {
                                if (value) {
                                  _draft.questionIds.add(field.questionId);
                                } else {
                                  _draft.questionIds.remove(field.questionId);
                                }
                              }),
                      ),
                      CatchText(
                        l.eventProfileQuestionAudience,
                        variant: CatchTextVariant.bodyMeta,
                        tone: CatchTextTone.secondary,
                      ),
                    ],
                  ),
              ],
            ),
          if (current.cardError != null)
            CatchSection.failed(
              key: const ValueKey<String>('event-profile-cards-failed'),
              title: choices.isEmpty ? l.eventProfileCard : null,
              message: l.loadFailedYourCards,
              retryLabel: l.sharedActionTryAgain,
              onRetry: widget.onReload,
            ),
          if (current.nextCursor != null)
            CatchButton(
              label: l.eventProfileMoreCards,
              variant: CatchButtonVariant.secondary,
              onPressed: disabled ? null : widget.onLoadMore,
            ),
          CatchStack(
            children: [
              CatchButton(
                label: l.eventProfilePreview,
                fullWidth: true,
                status: current.busy
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: disabled
                    ? null
                    : () => widget.onSave(_draft.selection()),
              ),
              CatchText(
                l.eventProfileEditAgain,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ],
        if (current.settings.selection != null)
          CatchButton(
            label: l.eventProfileStop,
            fullWidth: true,
            variant: CatchButtonVariant.secondary,
            onPressed: current.busy ? null : () => widget.onSave(null),
          ),
      ],
    );
  }
}
