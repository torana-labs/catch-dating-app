import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessRevealWaitingNotice extends StatelessWidget {
  const EventSuccessRevealWaitingNotice({super.key, required this.kind});

  final EventSuccessRevealAssignmentKind kind;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return CatchLegacySurface(
      radius: CatchRadius.sm,
      backgroundColor: t.primarySoft,
      borderSpec: CatchBorder.resolve(
        t,
        CatchBorderRole.boundary,
        color: t.primary.withValues(alpha: CatchOpacity.revealSurfaceBorder),
      ),
      padding: CatchInsets.contentDense,
      child: Row(
        children: [
          Icon(CatchIcons.lockedUntil, color: t.primary),
          gapW10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CatchLegacyText(
                  context
                      .l10n
                      .eventSuccessEventSuccessLiveRevealWidgetsTextTheRoomIsHolding,
                  variant: CatchLegacyTextVariant.sectionTitle,
                ),
                gapH2,
                CatchLegacyText(
                  context.l10n
                      .eventSuccessEventSuccessLiveRevealWidgetsTextTheHostControlsThe(
                        assignmentNoun: kind.assignmentNoun,
                      ),
                  variant: CatchLegacyTextVariant.supporting,
                  color: t.ink2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
