import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// While the countdown runs: no names yet, and the clue that is live.
class EventSuccessCountdownNoticeRowList extends StatelessWidget {
  const EventSuccessCountdownNoticeRowList({super.key, required this.clue});

  final String clue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        EventSuccessCountdownNotice(
          icon: CatchIcons.hide,
          title: l10n
              .eventSuccessEventSuccessLiveRevealWidgetsTitleNoNamesShownYet,
          body: l10n
              .eventSuccessEventSuccessLiveRevealWidgetsBodyPartnerDetailsStayLocked,
        ),
        EventSuccessCountdownNotice(
          icon: CatchIcons.tip,
          title: l10n.eventSuccessEventSuccessLiveRevealWidgetsTitleClueIsLive,
          body: clue,
        ),
      ],
    );
  }
}

/// One countdown note: an icon, a title and a line under it.
class EventSuccessCountdownNotice extends StatelessWidget {
  const EventSuccessCountdownNotice({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return CatchNotice.inline(
      tone: CatchNoticeTone.neutral,
      icon: icon,
      title: title,
      body: body,
    );
  }
}
