import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One decision as a sheet: what it is about, the choices, and the one button
/// that fits where the decision stands.
///
/// The choices keep their look in every [phase]. Outside
/// [EventAssistancePhase.ready] they take no taps, which their own callbacks
/// see to.
class EventAssistanceDecisionSheet extends StatelessWidget {
  const EventAssistanceDecisionSheet(
    this.children, {
    super.key,
    required this.title,
    required this.phase,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.save,
    this.subtitle,
    this.fact,
    this.readOnly,
    this.secondary,
    this.reloads = false,
    this.error,
    this.retryLabel,
    this.unconfirmed,
    this.changed,
    this.saved,
  });

  final List<Widget> children;
  final String title;
  final String? subtitle;

  /// What it is about, beside the title, such as the group.
  final String? fact;
  final EventAssistancePhase phase;

  /// The button that saves; null when there is nothing to decide.
  final CatchDockAction? save;

  /// Why there is nothing to decide, in the place of [save].
  final String? readOnly;

  /// What else can be done while nothing is on its way.
  final CatchDockAction? secondary;

  /// Offers Reload beside the title too, for what others change meanwhile.
  final bool reloads;
  final VoidCallback? onRetry, onReload;
  final VoidCallback onDone;
  final Object? error;

  /// The button that sends the same choice again.
  final String? retryLabel;

  /// What to say when no answer came, when something changed meanwhile and
  /// when it is saved.
  final String? unconfirmed, changed, saved;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = this.error;
    final save = this.save;
    final reason = error == null
        ? null
        : appErrorMessage(error, l10n: l10n, context: AppErrorContext.event);
    final closed = phase == EventAssistancePhase.ready && readOnly != null;
    // One message at a time: what failed says more than that something changed.
    // While nobody knows whether it was saved, that comes first, then why.
    final (message, tone) = switch (phase) {
      EventAssistancePhase.retryRequired => (
        [
          unconfirmed ?? l10n.eventAssistanceVisitUnconfirmed,
          // The words for an unknown cause would only say it again.
          if (reason !=
              l10n.coreAppErrorMessageVisiblecopySomethingWentWrongPlease)
            ?reason,
        ].join(' '),
        CatchNoticeTone.warning,
      ),
      EventAssistancePhase.refreshRequired when error == null => (
        changed ?? l10n.eventAssistanceVisitReviewAgain,
        CatchNoticeTone.warning,
      ),
      EventAssistancePhase.saved => (
        saved ?? l10n.eventAssistanceGroupSaved,
        CatchNoticeTone.success,
      ),
      EventAssistancePhase.ready when closed => (
        readOnly,
        CatchNoticeTone.neutral,
      ),
      _ => (null, CatchNoticeTone.neutral),
    };
    final done = CatchDockAction(
      key: const ValueKey('assistance.done'),
      label: l10n.sharedActionDone,
      onPressed: onDone,
    );
    return CatchSheet.sections(
      [
        ...children,
        if (message != null) CatchNotice.inline(body: message, tone: tone),
      ],
      title: title,
      subtitle: subtitle,
      action:
          onReload != null &&
              (closed || reloads && phase == EventAssistancePhase.ready)
          ? CatchSectionAction(
              label: l10n.eventAssistanceVisitReload,
              onPressed: onReload,
            )
          : fact == null
          ? null
          : CatchSectionAction.fact(fact!),
      error: phase == EventAssistancePhase.retryRequired ? null : reason,
      primary: switch (phase) {
        EventAssistancePhase.ready => closed ? null : save,
        EventAssistancePhase.submitting => CatchDockAction(
          key: save?.key,
          label: save?.label ?? l10n.eventAssistanceVisitSaving,
          loading: true,
          onPressed: save?.onPressed,
        ),
        EventAssistancePhase.retryRequired => CatchDockAction(
          key: const ValueKey('assistance.retry'),
          label: retryLabel ?? l10n.eventAssistanceVisitRetry,
          onPressed: onRetry,
        ),
        EventAssistancePhase.refreshRequired => CatchDockAction(
          key: const ValueKey('assistance.reload'),
          label: l10n.eventAssistanceVisitReload,
          onPressed: onReload,
        ),
        EventAssistancePhase.saved => null,
      },
      secondary: switch (phase) {
        EventAssistancePhase.ready =>
          secondary ?? (closed || save == null ? done : null),
        EventAssistancePhase.submitting => secondary,
        _ => done,
      },
    );
  }
}
