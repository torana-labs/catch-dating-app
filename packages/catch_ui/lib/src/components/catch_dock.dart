import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:material_ui/material_ui.dart';

/// Where the dock sits. `auto` is a bar fixed to the bottom on compact and
/// medium windows and a floating card on expanded ones; `pane` is the
/// decision bar at the foot of a detail pane.
enum CatchDockPlacement { auto, bar, card, pane }

/// How the primary dock action is filled: [primary] ink, or [accent] the
/// event colour of the nearest CatchRoot (games when it has none), for the
/// one moment that belongs to the format (reveal the tables).
enum CatchDockActionEmphasis { primary, accent }

/// One dock action.
@immutable
class CatchDockAction {
  const CatchDockAction({
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.emphasis = CatchDockActionEmphasis.primary,
    this.accentColor,
    this.key,
  });

  final String label;

  /// Null disables the action.
  final VoidCallback? onPressed;

  /// A leading icon.
  final IconData? icon;
  final bool loading;

  /// The primary action only.
  final CatchDockActionEmphasis emphasis;

  /// The primary action only: a fill the caller resolved, such as an event's
  /// activity colour, in place of [emphasis].
  final Color? accentColor;

  /// The action's button, for tests and analytics.
  final Key? key;
}

/// The one-line note above a pane dock's actions ("Why? Only your team sees
/// this").
@immutable
class CatchDockNote {
  const CatchDockNote({
    required this.label,
    required this.controller,
    this.placeholder,
    this.onChanged,
  });

  final String label;
  final String? placeholder;

  /// Owned by the caller, so the note survives rebuilds.
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
}

/// The bottom action bar: one primary action, with a secondary action or a
/// summary beside it, in the system's four placements.
///
/// A bar or a card puts the summary (a price, a date, a count) or the quiet
/// secondary action first and lets the large primary fill the rest. A pane
/// dock puts the note field above a row of what comes next (or the summary)
/// and the actions: the refusing action as a quiet danger button, the
/// secondary, then the primary. Inside a CatchScreen the dock sits below the
/// body, so the body never runs under it. A [header] sits above the actions
/// in every placement: an offline notice, upload progress; a [footer] sits
/// below them: a footnote. Past a fifth of the screen height, at large text,
/// the header and the footer scroll rather than take the screen.
///
/// The bar and the pane are one surface with the page: they paint the ground
/// of the page above them through the home indicator to the bottom edge, and
/// draw their top hairline only while the body's content runs on beneath
/// them, as iOS bottom bars do. The dock follows the body's scroll through
/// the scaffold around it, as an app bar does, so only the dock rebuilds;
/// outside a scaffold it reads [CatchScreenScope].
class CatchDock extends StatefulWidget {
  const CatchDock({
    super.key,
    required CatchDockAction this.primary,
    this.secondary,
    this.summary,
    this.placement = CatchDockPlacement.auto,
    this.danger,
    this.note,
    this.next,
    this.header,
    this.footer,
  }) : child = null;

  /// The dock's surface around controls the caller lays out: a demo console,
  /// a member count beside two actions. Use the default constructor whenever
  /// the dock is one primary action.
  const CatchDock.custom({
    super.key,
    required Widget this.child,
    this.placement = CatchDockPlacement.auto,
    this.header,
    this.footer,
  }) : primary = null,
       secondary = null,
       summary = null,
       danger = null,
       note = null,
       next = null;

  /// Null only in [CatchDock.custom].
  final CatchDockAction? primary;
  final CatchDockAction? secondary;

  /// Before the primary: a price, a date, a count. It replaces the secondary
  /// action in a bar or a card.
  final Widget? summary;
  final CatchDockPlacement placement;

  /// `pane` only: the refusing action (Reject, Decline).
  final CatchDockAction? danger;

  /// `pane` only: the note field above the actions.
  final CatchDockNote? note;

  /// `pane` only: what happens after the decision ("Then: Harbor Social · 3
  /// left"), in place of the summary.
  final Widget? next;

  /// Above the actions: a status line such as "Offline · 3 check-ins to
  /// send".
  final Widget? header;

  /// Below the actions: a footnote such as "Free to join, leave anytime".
  final Widget? footer;

  /// [CatchDock.custom]: the controls in place of the actions.
  final Widget? child;

  /// [placement] resolved against the CatchRoot size class.
  CatchDockPlacement placementOf(BuildContext context) =>
      placement != CatchDockPlacement.auto
      ? placement
      : CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded
      ? CatchDockPlacement.card
      : CatchDockPlacement.bar;

  @override
  State<CatchDock> createState() => _CatchDockState();
}

class _CatchDockState extends State<CatchDock> {
  ScrollNotificationObserverState? _observer;

  /// The body's scroll as the scaffold reports it; null until it does.
  CatchScreenScopeData? _observed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = ScrollNotificationObserver.maybeOf(context);
    if (identical(observer, _observer)) return;
    _observer?.removeListener(_handleScroll);
    _observer = observer?..addListener(_handleScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_handleScroll);
    super.dispose();
  }

  void _handleScroll(ScrollNotification notification) {
    // Only the body counts: not the dock's own scrolling text or controls,
    // and not content the dock is laid out inside and moves with.
    final source = notification.context;
    final sender = source?.findAncestorStateOfType<ScrollableState>();
    if (sender == null || _scrollsWith(sender) || _contains(source!)) return;
    final observed = _observed ?? const CatchScreenScopeData(scrolled: false);
    final data = observed.after(notification, context);
    if (data != null && data != _observed) setState(() => _observed = data);
  }

  bool _contains(BuildContext source) {
    var inside = false;
    source.visitAncestorElements((element) {
      inside = identical(element, context);
      return !inside;
    });
    return inside;
  }

  bool _scrollsWith(ScrollableState scrollable) {
    var inside = false;
    context.visitAncestorElements((element) {
      inside =
          element is StatefulElement && identical(element.state, scrollable);
      return !inside;
    });
    return inside;
  }

  @override
  Widget build(BuildContext context) {
    final CatchDock(
      :primary,
      :secondary,
      :summary,
      :danger,
      :note,
      :next,
      :child,
    ) = widget;
    final tokens = CatchTokens.of(context);
    final place = widget.placementOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final gutter = switch (CatchRootScope.sizeClassOf(context)) {
      CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
      CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
      CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
    };
    final screen = _observed ?? CatchScreenScope.maybeOf(context);
    // The page's own ground, or nothing until the page reports it: the
    // scaffold behind the dock then shows through, which is the same colour.
    final surface = BoxDecoration(
      color: screen?.ground,
      border: screen?.contentBelow ?? false
          ? Border(top: BorderSide(color: tokens.line))
          : null,
    );
    final lead = place == CatchDockPlacement.pane ? next ?? summary : summary;
    // The dock's own text must not take the screen at large text sizes: past
    // a fifth of the screen height it scrolls, and its scrolling is its own.
    final textBound = BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height / 5,
    );
    final [header, footer] = [
      for (final slot in [widget.header, widget.footer])
        slot == null
            ? null
            : NotificationListener<Notification>(
                onNotification: (notification) =>
                    notification is ScrollNotification ||
                    notification is ScrollMetricsNotification,
                child: ConstrainedBox(
                  constraints: textBound,
                  child: SingleChildScrollView(primary: false, child: slot),
                ),
              ),
    ];
    final accent =
        primary?.accentColor == null &&
            primary?.emphasis == CatchDockActionEmphasis.accent
        ? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.games
        : null;
    final primaryButton = primary == null
        ? null
        : CatchButton(
            key: primary.key,
            label: primary.label,
            onPressed: primary.onPressed,
            size: place == CatchDockPlacement.pane
                ? CatchButtonSize.md
                : CatchButtonSize.lg,
            fullWidth: place != CatchDockPlacement.pane,
            accentColor: primary.accentColor,
            backgroundColor: accent?.accent,
            foregroundColor: accent?.ink,
            status: primary.loading
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            leading: primary.icon == null ? null : Icon(primary.icon),
          );

    if (place == CatchDockPlacement.pane) {
      return DecoratedBox(
        key: const ValueKey<String>('catch_dock.pane'),
        decoration: surface,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            CatchSpacing.s6,
            CatchSpacing.s4,
            CatchSpacing.s6,
            safeBottom + CatchSpacing.s4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.s3,
            children: [
              ?header,
              if (note != null)
                CatchTextInput(
                  controller: note.controller,
                  onChanged: note.onChanged,
                  decoration: InputDecoration(
                    labelText: note.label,
                    hintText: note.placeholder,
                  ),
                ),
              if (primaryButton == null)
                ?child
              else
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: CatchSpacing.s3,
                  runSpacing: CatchSpacing.s3,
                  children: [
                    ?lead,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: CatchSpacing.s2,
                      children: [
                        if (danger != null)
                          CatchButton(
                            key: danger.key,
                            label: danger.label,
                            onPressed: danger.onPressed,
                            variant: CatchButtonVariant.quiet,
                            size: CatchButtonSize.md,
                            foregroundColor: tokens.deepCoral,
                          ),
                        if (secondary != null)
                          CatchButton(
                            key: secondary.key,
                            label: secondary.label,
                            onPressed: secondary.onPressed,
                            variant: CatchButtonVariant.secondary,
                            size: CatchButtonSize.md,
                          ),
                        primaryButton,
                      ],
                    ),
                  ],
                ),
              ?footer,
            ],
          ),
        ),
      );
    }

    final first = lead != null
        ? Padding(
            padding: const EdgeInsetsDirectional.only(end: CatchSpacing.s2),
            child: lead,
          )
        : secondary == null
        ? null
        : CatchButton(
            key: secondary.key,
            label: secondary.label,
            onPressed: secondary.onPressed,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.lg,
          );
    // The summary or secondary takes its own width, up to half the bar; the
    // primary fills the rest.
    final actions = primaryButton == null
        ? child!
        : LayoutBuilder(
            builder: (context, constraints) => Row(
              spacing: CatchSpacing.micro10,
              children: [
                if (first != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 2,
                    ),
                    child: first,
                  ),
                Expanded(child: primaryButton),
              ],
            ),
          );
    if (place == CatchDockPlacement.card) {
      return Padding(
        key: const ValueKey<String>('catch_dock.card'),
        padding: EdgeInsets.fromLTRB(
          gutter,
          CatchSpacing.s3,
          gutter,
          safeBottom + CatchSpacing.s4,
        ),
        child: CatchSurface(
          block: CatchSurfaceBlock.floating,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.micro10,
            children: [
              ?header,
              if (primaryButton == null)
                actions
              else ...[
                ?first,
                primaryButton,
              ],
              ?footer,
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      key: const ValueKey<String>('catch_dock.bar'),
      decoration: surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter,
          CatchSpacing.s3,
          gutter,
          safeBottom + CatchSpacing.s2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: CatchSpacing.s2,
          children: [?header, actions, ?footer],
        ),
      ),
    );
  }
}
