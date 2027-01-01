import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everything that needs the host tonight, grouped as the board groups it:
/// guests left out of every group and open intro requests (the old
/// console's alerts, read only), then guests who asked, guests who arrived
/// late and messages that did not arrive. Each need keeps its one action.
class HostLiveNeedsBody extends StatelessWidget {
  const HostLiveNeedsBody({
    super.key,
    required this.needs,
    required this.now,
    required this.onOpenNeed,
    this.checking = false,
    this.error,
    this.onRetry,
    this.alerts = const HostLiveNightAlerts(),
    this.placeErrors = const {},
  });

  final List<HostLiveNeed> needs;
  final DateTime now;
  final ValueChanged<HostLiveNeed> onOpenNeed;

  /// A source has not answered yet, so an empty list is not an all-clear.
  final bool checking;

  /// A source failed before it answered; the page says so with Try again.
  final Object? error;
  final VoidCallback? onRetry;

  /// Guests left out of every group, then open intro requests, above the
  /// needs.
  final HostLiveNightAlerts alerts;

  /// Why a late arrival found no place, by the need it is.
  final Map<String, Object> placeErrors;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.sections([
      CatchText(
        l10n.hostLiveNeedsPageTitle,
        variant: CatchTextVariant.pageTitle,
      ),
      if (alerts.leftOut.isNotEmpty)
        CatchSection(
          key: const ValueKey<String>('host-live-needs-left-out'),
          kicker: l10n.eventSuccessControlRoomExclusionAlertBody(
            count: alerts.leftOut.length,
            minutes: alerts.leftOutMinutes,
          ),
          title: l10n.eventSuccessControlRoomExclusionAlertTitle,
          children: [
            for (final person in alerts.leftOut)
              CatchPersonRow(
                key: ValueKey<String>('host-live-left-out-${person.uid}'),
                name: person.name,
                imageUrl: person.photoUrl,
              ),
          ],
        ),
      if (alerts.intros.isNotEmpty)
        CatchSection(
          key: const ValueKey<String>('host-live-needs-intros'),
          title: l10n.eventSuccessEventSuccessHostSharedTextHelpMeSayHi,
          children: [
            for (final intro in alerts.intros)
              // A person row cuts its support at two lines, and the note is
              // what the guest wrote.
              CatchIndexRow(
                key: ValueKey<String>('host-live-intro-${intro.id}'),
                title:
                    intro.requesterName ??
                    l10n.eventSuccessEventSuccessHostSharedVisiblecopyAttendee,
                titleMaxLines: 3,
                subtitle: l10n
                    .eventSuccessEventSuccessHostSharedVisiblecopyAskedForHelpMeeting(
                      targetName:
                          intro.targetName ??
                          l10n.eventSuccessEventSuccessHostSharedVisiblecopyThisAttendee,
                    ),
                body: intro.note,
                leading: CatchAvatar.system(
                  size: CatchAvatarSize.md,
                  name: intro.requesterName ?? '',
                  imageUrl: intro.requesterPhotoUrl,
                ),
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
          ],
        ),
      if (error case final error?)
        CatchLocalizedErrorBanner(
          error,
          key: const ValueKey<String>('host-live-needs-error'),
          onRetry: onRetry,
        ),
      if (needs.isEmpty && alerts.isEmpty)
        CatchSection(
          note: checking ? l10n.hostLiveNeedsChecking : null,
          empty: checking || error != null ? null : l10n.hostLiveNeedsEmpty,
          children: const [],
        ),
      // Each row says what happened, so the kinds need no headings.
      if (needs.isNotEmpty)
        CatchSection(
          children: [
            for (final need in needs) ...[
              if (placeErrors[need.id] case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              HostLiveNeedRow(
                key: ValueKey<String>('host-live-needs-${need.id}'),
                need: need,
                now: now,
                onAction: () => onOpenNeed(need),
              ),
            ],
          ],
        ),
    ], lane: CatchPageBodySize.reading);
  }
}
