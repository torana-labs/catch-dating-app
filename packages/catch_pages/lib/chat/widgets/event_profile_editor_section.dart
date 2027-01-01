import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat_profile.dart';
import 'package:catch_pages/chat/event_profile_controller.dart';
import 'package:catch_pages/chat/event_profile_copy.dart';
import 'package:catch_pages/chat/widgets/event_profile_answer_field.dart';
import 'package:catch_pages/chat/widgets/event_profile_photo_field.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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

  /// Nothing can be picked while a change is on its way: it would be lost.
  void _pick(VoidCallback change) {
    if (!widget.state.busy) setState(change);
  }

  /// What was asked for last; while it is on its way only it shows so.
  _Asked? _asked;

  void _ask(_Asked asked, VoidCallback run) {
    if (widget.state.busy) return;
    // An open keyboard would go on writing into what is already on its way.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _asked = asked);
    run();
  }

  CatchButtonStatus _statusOf(_Asked button) =>
      widget.state.busy && _asked == button
      ? CatchButtonStatus.loading
      : CatchButtonStatus.idle;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, current = widget.state;
    final fields = eventCardFields(current.card, current.settings.organizerId);
    final choices = {
      for (final row in current.cards) row.responseId: row.formTitle,
    };
    if (current.card case final card?) {
      choices[card.responseId] = card.formTitle;
    }
    return CatchFormScope(
      limits: _sharedLimits,
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(l.eventProfileDisclosure),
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
                CatchTextField(
                  key: const ValueKey('event-profile-first-name'),
                  // No contract: the sharing contract caps the chosen name.
                  field: _SharedField.firstName,
                  label: l.eventProfileFirstName,
                  optional: true,
                  value: _draft.firstName ?? '',
                  onChanged: (name) => setState(() => _draft.firstName = name),
                ),
                CatchTextField.paragraph(
                  key: const ValueKey('event-profile-introduction'),
                  // No contract: the sharing contract caps the introduction.
                  field: _SharedField.introduction,
                  label: l.eventProfileIntroduction,
                  optional: true,
                  value: _draft.introduction ?? '',
                  onChanged: (text) =>
                      setState(() => _draft.introduction = text),
                ),
              ],
            ),
            if (current.settings.coreFields.isNotEmpty)
              CatchSection(
                title: l.eventProfileCore,
                children: [
                  for (final field in current.settings.coreFields)
                    EventProfileAnswerField.share(
                      label: l.hostFormPersonFieldName(field: field.id),
                      answer: eventProfileValue(context, field),
                      selected: _draft.coreFieldIds.contains(field.id),
                      onChanged: (value) => _pick(() {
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
              children: [
                if (current.settings.photoIds.isEmpty)
                  CatchText(
                    l.eventProfileNoPhoto,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                for (final (index, id) in current.settings.photoIds.indexed)
                  if (widget.photos[id] case final image?)
                    EventProfilePhotoField(
                      key: ValueKey(id),
                      image: image,
                      label: l.eventProfilePhotoLabel(number: index + 1),
                      selected: _draft.photoId == id,
                      onChanged: (value) =>
                          _pick(() => _draft.photoId = value ? id : null),
                    )
                  else
                    CatchText(
                      l.eventProfilePhotoUnavailable,
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                    ),
              ],
            ),
            CatchSection(
              title: l.eventProfileCard,
              children: [
                CatchText(
                  l.eventProfileCardDisclosure,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
                if (choices.isNotEmpty)
                  CatchChoiceField<String>(
                    label: l.eventProfileChooseCard,
                    value: current.card?.responseId ?? '',
                    options: [
                      CatchSelectionMenuItem(
                        value: '',
                        label: l.eventProfileNoCard,
                      ),
                      for (final MapEntry(key: id, value: title)
                          in choices.entries)
                        CatchSelectionMenuItem(value: id, label: title),
                    ],
                    onChanged: (id) => _ask(
                      _Asked.card,
                      () => widget.onChooseCard(id == '' ? null : id),
                    ),
                  ),
                if (current.busy && _asked == _Asked.card)
                  const CatchLoadingIndicator(),
                if (choices.isEmpty &&
                    current.nextCursor == null &&
                    current.cardError == null)
                  CatchText(
                    l.eventProfileNoCards,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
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
                        onChanged: (value) => _pick(() {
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
            if (current.cardError case final error?)
              CatchLocalizedErrorState(error, onRetry: widget.onReload),
            if (current.nextCursor != null)
              CatchButton(
                label: l.eventProfileMoreCards,
                variant: CatchButtonVariant.secondary,
                status: _statusOf(_Asked.more),
                onPressed: () => _ask(_Asked.more, widget.onLoadMore),
              ),
            CatchStack(
              children: [
                CatchButton(
                  label: l.eventProfilePreview,
                  fullWidth: true,
                  status: _statusOf(_Asked.preview),
                  onPressed: () => _ask(
                    _Asked.preview,
                    () => widget.onSave(_draft.selection()),
                  ),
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
              status: _statusOf(_Asked.stop),
              onPressed: () => _ask(_Asked.stop, () => widget.onSave(null)),
            ),
        ],
      ),
    );
  }
}

enum _Asked { preview, stop, more, card }

enum _SharedField { firstName, introduction }

/// The lengths `EventProfileSelection` takes.
const _sharedLimits = <_SharedField, CatchFieldLimits>{
  _SharedField.firstName: CatchFieldLimits(maxLength: 80),
  _SharedField.introduction: CatchFieldLimits(maxLength: 500),
};
