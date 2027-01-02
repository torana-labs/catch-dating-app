import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat_profile.dart';
import 'package:catch_pages/chat/event_profile_controller.dart';
import 'package:catch_pages/chat/event_profile_copy.dart';
import 'package:catch_pages/chat/event_profile_samples.dart';
import 'package:catch_pages/chat/widgets/event_profile_answer_field.dart';
import 'package:catch_pages/chat/widgets/event_profile_photo_field.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The page where someone picks what an event chat sees of them: their name and
/// words for this event, profile details, a photo and answers from one card.
/// Nothing is picked until they pick it.
class EventProfileEditorBody extends StatefulWidget {
  const EventProfileEditorBody({
    super.key,
    required this.value,
    required this.onRetry,
    required this.onSave,
    required this.onChooseCard,
    required this.onLoadMore,
    required this.onReload,
    this.photos = const {},
  });
  final AsyncValue<EventProfileEditorState> value;

  /// Loads the page again after it failed.
  final VoidCallback onRetry;
  final Map<String, ImageProvider> photos;

  /// Saves the choices of the state it is handed; null stops sharing.
  final void Function(EventProfileEditorState, EventProfileSelection?) onSave;
  final void Function(EventProfileEditorState, String?) onChooseCard;
  final VoidCallback onLoadMore, onReload;
  @override
  State<EventProfileEditorBody> createState() => _EventProfileEditorBodyState();
}

class _EventProfileEditorBodyState extends State<EventProfileEditorBody> {
  /// What was on the page last. It outlives a reload, so nothing typed is lost
  /// while the page loads again or after it failed.
  EventProfileEditorState? _shown;
  late EventProfileDraft _draft;
  @override
  void initState() {
    super.initState();
    _show(_ready);
  }

  @override
  void didUpdateWidget(EventProfileEditorBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    _show(_ready);
  }

  EventProfileEditorState? get _ready {
    final shown = catchAsyncStateFromAsyncValue(widget.value);
    return shown.isSettledData ? shown.value : null;
  }

  /// Takes over [state]. What was picked stays as long as it is still about
  /// the same person, profile and membership.
  void _show(EventProfileEditorState? state) {
    if (state == null) return;
    final old = _shown;
    _shown = state;
    if (old == null || old.uid != state.uid) {
      _draft = EventProfileDraft(state.settings, state.card);
      _asked = null;
      return;
    }
    if (identical(old.settings, state.settings) &&
        identical(old.card, state.card)) {
      return;
    }
    final previous = _draft;
    _draft = EventProfileDraft(state.settings, state.card);
    final before = old.settings, after = state.settings;
    if (before.revision != after.revision ||
        before.profileRevision != after.profileRevision ||
        before.membershipRevision != after.membershipRevision) {
      return;
    }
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
    if (old.card?.responseId == state.card?.responseId &&
        old.card?.cardRevision == state.card?.cardRevision) {
      _draft.questionIds
        ..clear()
        ..addAll(
          previous.questionIds.intersection(
            eventCardFields(
              state.card,
              after.organizerId,
            ).map((f) => f.questionId).toSet(),
          ),
        );
    }
  }

  bool get _busy => _ready?.busy ?? false;

  /// Nothing can be picked while a change is on its way: it would be lost.
  void _pick(VoidCallback change) {
    if (!_busy) setState(change);
  }

  /// What was asked for last; while it is on its way only it shows so.
  _Asked? _asked;

  void _ask(_Asked asked, VoidCallback run) {
    if (_busy) return;
    // An open keyboard would go on writing into what is already on its way.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _asked = asked);
    run();
  }

  CatchButtonStatus _statusOf(_Asked button) => _busy && _asked == button
      ? CatchButtonStatus.loading
      : CatchButtonStatus.idle;

  @override
  Widget build(BuildContext context) => CatchFormScope(
    limits: _sharedLimits,
    child: CatchAsyncBody<EventProfileEditorState>(
      value: widget.value,
      // What may not be seen once the person is out of the chat.
      retainDataOn: const {},
      sample: eventProfileEditorSample,
      lane: CatchPageBodySize.reading,
      failed: context.l10n.eventProfileNotLoaded,
      onRetry: widget.onRetry,
      sectionsBuilder: (current) {
        // The loading shape has nothing picked and nothing of anyone's.
        final draft = identical(current, _shown)
            ? _draft
            : EventProfileDraft(current.settings, current.card);
        final l = context.l10n;
        final fields = eventCardFields(
          current.card,
          current.settings.organizerId,
        );
        final choices = {
          for (final row in current.cards) row.responseId: row.formTitle,
        };
        if (current.card case final card?) {
          choices[card.responseId] = card.formTitle;
        }
        final cardError = current.cardError;
        return [
          CatchStack(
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
                  value: draft.firstName ?? '',
                  onChanged: (name) => setState(() => draft.firstName = name),
                ),
                CatchTextField.paragraph(
                  key: const ValueKey('event-profile-introduction'),
                  // No contract: the sharing contract caps the introduction.
                  field: _SharedField.introduction,
                  label: l.eventProfileIntroduction,
                  optional: true,
                  value: draft.introduction ?? '',
                  onChanged: (text) =>
                      setState(() => draft.introduction = text),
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
                      selected: draft.coreFieldIds.contains(field.id),
                      onChanged: (value) => _pick(() {
                        if (value) {
                          draft.coreFieldIds.add(field.id);
                        } else {
                          draft.coreFieldIds.remove(field.id);
                        }
                      }),
                    ),
                ],
              ),
            CatchSection(
              title: l.eventProfilePhoto,
              empty: l.eventProfileNoPhoto,
              children: [
                for (final (index, id) in current.settings.photoIds.indexed)
                  if (widget.photos[id] case final image?)
                    EventProfilePhotoField(
                      key: ValueKey(id),
                      image: image,
                      label: l.eventProfilePhotoLabel(number: index + 1),
                      selected: draft.photoId == id,
                      onChanged: (value) =>
                          _pick(() => draft.photoId = value ? id : null),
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
              footer: fields.isEmpty
                  ? null
                  : CatchText(
                      l.eventProfileQuestionAudience,
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                    ),
              more: cardError == null && current.nextCursor == null
                  ? null
                  : CatchSectionMore(
                      label: cardError == null
                          ? l.eventProfileMoreCards
                          : l.sharedActionTryAgain,
                      status: _statusOf(_Asked.more),
                      error: cardError == null
                          ? null
                          : appErrorMessage(cardError, l10n: l),
                      onPressed: cardError == null
                          ? () => _ask(_Asked.more, widget.onLoadMore)
                          : widget.onReload,
                    ),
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
                      () => widget.onChooseCard(current, id == '' ? null : id),
                    ),
                  ),
                if (choices.isEmpty &&
                    current.nextCursor == null &&
                    cardError == null)
                  CatchText(
                    l.eventProfileNoCards,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                // Another card is on its way: the answers it will bring.
                if (current.busy && _asked == _Asked.card)
                  for (final field
                      in eventProfileEditorSample.settings.coreFields)
                    CatchSkeleton.content(
                      child: EventProfileAnswerField.share(
                        label: l.hostFormPersonFieldName(field: field.id),
                        answer: eventProfileValue(context, field),
                        selected: false,
                        onChanged: null,
                      ),
                    )
                else
                  for (final field in fields)
                    EventProfileAnswerField.share(
                      label: field.label,
                      answer: field.answerText(
                        yes: l.formProfileYes,
                        no: l.formProfileNo,
                        empty: l.formProfileEmptyAnswer,
                        attachment: l.formProfileAttachment,
                      ),
                      selected: draft.questionIds.contains(field.questionId),
                      onChanged: (value) => _pick(() {
                        if (value) {
                          draft.questionIds.add(field.questionId);
                        } else {
                          draft.questionIds.remove(field.questionId);
                        }
                      }),
                    ),
              ],
            ),
            CatchStack(
              children: [
                CatchButton(
                  label: l.eventProfilePreview,
                  fullWidth: true,
                  status: _statusOf(_Asked.preview),
                  onPressed: () => _ask(
                    _Asked.preview,
                    () => widget.onSave(current, draft.selection()),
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
              onPressed: () =>
                  _ask(_Asked.stop, () => widget.onSave(current, null)),
            ),
        ];
      },
    ),
  );
}

enum _Asked { preview, stop, more, card }

enum _SharedField { firstName, introduction }

/// The lengths `EventProfileSelection` takes.
const _sharedLimits = <_SharedField, CatchFieldLimits>{
  _SharedField.firstName: CatchFieldLimits(maxLength: 80),
  _SharedField.introduction: CatchFieldLimits(maxLength: 500),
};
