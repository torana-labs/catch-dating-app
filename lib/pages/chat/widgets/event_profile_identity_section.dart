import 'dart:async';

import 'package:catch_dating_app/contexts/messaging/domain/event_chat_profile.dart';
import 'package:catch_dating_app/pages/chat/event_profile_copy.dart';
import 'package:catch_dating_app/pages/chat/widgets/event_profile_answer_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the protected event projection with an ephemeral in-memory photo.
class EventProfileIdentitySection extends StatefulWidget {
  const EventProfileIdentitySection({super.key, required this.profile});
  final EventParticipantProfile profile;
  @override
  State<EventProfileIdentitySection> createState() =>
      _EventProfileIdentitySectionState();
}

class _EventProfileIdentitySectionState
    extends State<EventProfileIdentitySection> {
  MemoryImage? _image;
  @override
  void initState() {
    super.initState();
    _replaceImage();
  }

  void _replaceImage() {
    final old = _image;
    if (old != null) unawaited(old.evict());
    final photo = widget.profile.photo;
    _image = photo == null ? null : MemoryImage(photo.bytes);
  }

  @override
  void didUpdateWidget(EventProfileIdentitySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.profile.photo, widget.profile.photo)) {
      _replaceImage();
    }
  }

  @override
  void dispose() {
    final image = _image;
    if (image != null) unawaited(image.evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile, l = context.l10n;
    final isEmpty =
        profile.coreFields.isEmpty &&
        profile.cardFields.isEmpty &&
        profile.photo == null &&
        profile.introduction == null;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchStack(
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              align: CatchStackAlign.center,
              gap: CatchStackGap.g16,
              children: [
                if (_image case final image?)
                  SizedBox.square(
                    dimension: CatchAvatarSize.xl.extent,
                    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt: protected in-memory bytes have no library image component yet (CAT-227)
                    child: ClipOval(
                      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt: protected in-memory bytes have no library image component yet (CAT-227)
                      child: Image(
                        image: image,
                        fit: BoxFit.cover,
                        semanticLabel: profile.displayName,
                        errorBuilder: (_, _, _) => CatchAvatar.system(
                          size: CatchAvatarSize.xl,
                          name: profile.displayName,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: CatchText(
                    profile.displayName,
                    variant: CatchTextVariant.pageTitle,
                  ),
                ),
              ],
            ),
            CatchText(
              l.eventProfileSharedHere,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
            if (profile.introduction case final introduction?)
              CatchText(introduction, variant: CatchTextVariant.bodyLead),
          ],
        ),
        if (isEmpty)
          CatchEmptyState(
            icon: CatchIcons.person,
            title: l.eventProfileEmpty,
            message: l.eventProfileEmptyBody,
          ),
        if (profile.coreFields.isNotEmpty)
          CatchSection.fieldRows(
            title: l.eventProfileCore,
            children: [
              for (final field in profile.coreFields)
                EventProfileAnswerField.read(
                  label: l.hostFormPersonFieldName(field: field.id),
                  answer: eventProfileValue(context, field),
                ),
            ],
          ),
        if (profile.cardFields.isNotEmpty)
          CatchSection.fieldRows(
            title: l.eventProfileSelectedAnswers,
            children: [
              for (final field in profile.cardFields)
                EventProfileAnswerField.read(
                  label: field.id,
                  answer: eventProfileValue(context, field, core: false),
                ),
            ],
          ),
      ],
    );
  }
}
