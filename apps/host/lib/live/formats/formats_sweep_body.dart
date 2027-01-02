import 'package:catch_host_app/events/event_close_out_body.dart';
import 'package:catch_host_app/live/formats/formats_sweep_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The return sweep in board order: how many are back of everyone checked
/// in, who is still out (each with Back or Home, and Call when they gave a
/// number), then the after-the-night switches close-out saves.
///
/// Not drawn, because nothing stores them: a note per guest, where they
/// were last seen, "regulars hear next month's route first" and messaging
/// one arrival group (the event broadcast reaches everyone booked).
class HostFormatsSweepBody extends StatelessWidget {
  const HostFormatsSweepBody({
    super.key,
    required this.state,
    required this.onAccounted,
    required this.onCall,
    required this.onRetry,
    this.marking = const <String>{},
    this.markErrors = const <String, Object>{},
    this.thankYou = false,
    this.onThankYou,
  });

  final HostFormatsSweepState state;

  /// Marks a guest back (a run) or home (a crawl).
  final ValueChanged<HostFormatsOut> onAccounted;

  /// Calls a guest on the number they gave.
  final ValueChanged<String> onCall;
  final VoidCallback onRetry;

  /// Guests whose mark is on its way, by attendee.
  final Set<String> marking;

  /// Why a guest's last mark was not saved, by attendee.
  final Map<String, Object> markErrors;

  /// The thank-you as the host has it now, saved or not.
  final bool thankYou;

  /// Flips it; null hides the switch.
  final ValueChanged<bool>? onThankYou;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsSweepState>(
      data: switch (state.status) {
        HostFormatsSweepStatus.loading => const CatchData.loading(),
        HostFormatsSweepStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsSweepFailed,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        ),
        HostFormatsSweepStatus.ready => CatchData.ready(state),
      },
      sample: HostFormatsSweepState.sample,
      sectionsBuilder: (state) {
        final crawl = state.kind == HostFormatsSweepKind.crawl;
        return [
          CatchStack(
            children: [
              CatchText(
                crawl
                    ? l10n.hostFormatsSweepHomeCount(count: state.accounted)
                    : l10n.hostFormatsSweepBackCount(count: state.accounted),
                variant: CatchTextVariant.displayTitle,
              ),
              CatchText(
                l10n.hostFormatsSweepOfTotal(total: state.checkedIn),
                tone: CatchTextTone.secondary,
              ),
              CatchText(
                state.finished
                    ? l10n.hostFormatsSweepAlreadyClosed
                    : crawl
                    ? l10n.hostFormatsSweepExplainCrawl
                    : l10n.hostFormatsSweepExplainRun,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostFormatsSweepStillOut,
            action: state.out.isEmpty
                ? null
                : CatchSectionAction.fact('${state.out.length}'),
            empty: l10n.hostFormatsSweepAllAccounted,
            children: [
              for (final person in state.out) ...[
                if (markErrors[person.attendeeId] case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                HostFormatsOutRow(
                  key: ValueKey<String>('formats-out-${person.attendeeId}'),
                  person: person,
                  crawl: crawl,
                  pending: marking.contains(person.attendeeId),
                  onAccounted: () => onAccounted(person),
                  onCall: onCall,
                ),
              ],
            ],
          ),
          if (onThankYou case final onThankYou?)
            CatchSection(
              title: l10n.hostFormatsSweepThen,
              children: [
                HostEventCloseOutThankYouRow(
                  on: thankYou,
                  onChanged: onThankYou,
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// Someone still out: their name and group, ending in Back or Home, with Call
/// as quiet text under them when they gave a number.
class HostFormatsOutRow extends StatelessWidget {
  const HostFormatsOutRow({
    super.key,
    required this.person,
    required this.crawl,
    required this.onAccounted,
    required this.onCall,
    this.pending = false,
  });

  final HostFormatsOut person;

  /// A crawl guest goes home; a runner comes back.
  final bool crawl;
  final VoidCallback onAccounted;
  final ValueChanged<String> onCall;

  /// Their mark is on its way.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final phone = person.phone;
    return CatchPersonRow(
      name: person.name,
      support: person.group,
      action: CatchRowEndAction(
        key: ValueKey<String>('formats-out-mark-${person.attendeeId}'),
        label: crawl
            ? l10n.hostFormatsSweepMarkHome
            : l10n.hostFormatsSweepMarkBack,
        busy: pending,
        onPressed: onAccounted,
      ),
      secondAction: phone == null
          ? null
          : CatchRowEndAction(
              key: ValueKey<String>('formats-out-call-${person.attendeeId}'),
              label: l10n.hostFormatsSweepCall,
              onPressed: () => onCall(phone),
            ),
    );
  }
}
