import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens one of the organiser's contact links.
typedef OrganizerContactActionHandler =
    void Function(OrganizerContactAction action);

/// The next event, as the board's ink spotlight: how soon, what and when,
/// the price with the places left, and its button. The whole spotlight
/// opens the event.
class OrganizerNextUpSection extends StatelessWidget {
  const OrganizerNextUpSection({
    super.key,
    required this.event,
    required this.now,
    this.onOpen,
  });

  final Event event;
  final DateTime now;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kicker = l10n.organizerPageNextUp(
      countdown: organizerPageCountdown(event.startTime, now, l10n),
    );
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: CatchSurfaceColor.ink,
      onPress: onOpen,
      semanticLabel: '$kicker. ${event.title}',
      child: CatchStack(
        gap: CatchStackGap.g8,
        children: [
          CatchText(kicker, variant: CatchTextVariant.labelKicker),
          CatchText(event.title, variant: CatchTextVariant.displaySm),
          CatchText(
            organizerPageEventWhen(event),
            variant: CatchTextVariant.bodySmall,
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
            children: [
              Flexible(
                child: CatchText(
                  organizerPageEventMeta(event, l10n),
                  variant: CatchTextVariant.labelAction,
                ),
              ),
              CatchButton(
                label: organizerPageEventAction(event, l10n),
                variant: CatchButtonVariant.light,
                size: CatchButtonSize.sm,
                onPressed: onOpen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The organiser's profiles (Instagram, phone, email) as the board's row of
/// round icon buttons under the links.
class OrganizerSocialsSection extends StatelessWidget {
  const OrganizerSocialsSection({
    super.key,
    required this.actions,
    this.onSelected,
  });

  final List<OrganizerContactAction> actions;
  final OrganizerContactActionHandler? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final select = onSelected;
    return Semantics(
      container: true,
      label: l10n.organizerPageSocialsLabel,
      child: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        wrap: true,
        children: [
          for (final action in actions)
            CatchIconAction.icon(
              key: ValueKey<String>('organizer-social-${action.kind.name}'),
              icon: switch (action.kind) {
                OrganizerContactActionKind.instagram => CatchIcons.photo,
                OrganizerContactActionKind.phone => CatchIcons.phone,
                OrganizerContactActionKind.email => CatchIcons.email,
              },
              tooltip: switch (action.kind) {
                OrganizerContactActionKind.instagram =>
                  l10n.organizerPageInstagram,
                OrganizerContactActionKind.phone => l10n.organizerPageCall,
                OrganizerContactActionKind.email => l10n.organizerPageEmail,
              },
              onPressed: select == null ? null : () => select(action),
            ),
        ],
      ),
    );
  }
}
