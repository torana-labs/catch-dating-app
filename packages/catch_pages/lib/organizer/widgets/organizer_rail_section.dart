import 'package:catch_events/domain/page_event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_draft.dart';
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

  final PageEvent event;
  final DateTime now;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kicker = l10n.organizerPageNextUp(
      countdown: organizerPageCountdown(event.localStartTime, now, l10n),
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

/// Said in the next event's place when there is none.
class OrganizerQuietSection extends StatelessWidget {
  const OrganizerQuietSection({super.key, required this.follows});

  final bool follows;

  @override
  Widget build(BuildContext context) => CatchSurface(
    child: CatchStack(
      gap: CatchStackGap.g2,
      children: [
        const CatchText(
          'Nothing on the calendar yet',
          variant: CatchTextVariant.titleRow,
        ),
        CatchText(
          follows
              ? 'New dates show in your Home feed.'
              : 'Follow, and new dates show in your Home feed.',
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    ),
  );
}

/// Where else to find them: the links they chose, then their profiles and
/// how to reach them, a row each.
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
    final links = OrganizerPageDraft.of(context)?.links ?? const [];
    return Semantics(
      container: true,
      label: l10n.organizerPageSocialsLabel,
      child: CatchSection(
        children: [
          for (final link in links)
            CatchIndexRow(
              icon: link.icon,
              title: link.title,
              subtitle: link.subtitle,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () {},
            ),
          for (final action in actions)
            CatchIndexRow(
              key: ValueKey<String>('organizer-social-${action.kind.name}'),
              icon: switch (action.kind) {
                OrganizerContactActionKind.instagram => CatchIcons.photo,
                OrganizerContactActionKind.phone => CatchIcons.phone,
                OrganizerContactActionKind.email => CatchIcons.email,
              },
              title: switch (action.kind) {
                OrganizerContactActionKind.instagram =>
                  l10n.organizerPageInstagram,
                OrganizerContactActionKind.phone => l10n.organizerPageCall,
                OrganizerContactActionKind.email => l10n.organizerPageEmail,
              },
              subtitle: action.label,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: select == null ? null : () => select(action),
            ),
        ],
      ),
    );
  }
}
