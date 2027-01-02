import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_row.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/foundations/catch_after_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:material_ui/material_ui.dart';

/// Where the dock sits. `auto` is a bar fixed to the bottom on compact and
/// medium windows and a floating card on expanded ones.
enum CatchDockPlacement { auto, bar, card }

/// The bottom action bar: one primary action, with a secondary action or a
/// summary beside it.
///
/// In a bar one action fills the row. Beside a secondary action the primary
/// keeps to its label's width at the trailing edge, and the secondary is text
/// that starts on the page's content edge; when a large text size leaves no
/// room for both on a line, the secondary takes its own line above. A
/// summary (a price, a date, a count) comes first and lets the primary fill
/// the rest. A card stacks the summary or secondary over the primary. A
/// [header] sits above the actions in either place: an offline notice, upload
/// progress; a [footer] sits below them: a footnote. Past a fifth of the
/// screen height, at large text, the header and the footer scroll rather than
/// take the screen. In either place they are no wider than a
/// page of reading.
///
/// The bar is one surface with the page: it paints the ground of the page
/// above it through the home indicator to the bottom edge, and never draws a
/// line; inside a CatchScreen the page scrolls under it and the screen fades
/// the page out above it. The dock follows the body's scroll through the
/// scaffold around it, as an app bar does, so only the dock rebuilds; outside
/// a scaffold it reads [CatchScreenScope].
class CatchDock extends StatefulWidget {
  const CatchDock({
    super.key,
    required CatchDockAction this.primary,
    this.secondary,
    this.summary,
    this.placement = CatchDockPlacement.auto,
    this.header,
    this.footer,
    this.pageWaits = true,
  }) : child = null;

  /// The dock's surface around controls the caller lays out: a demo console,
  /// a member count beside two actions. Use the default constructor whenever
  /// the dock is one primary action.
  const CatchDock.custom({super.key, required Widget this.child, this.header})
    : pageWaits = true,
      placement = CatchDockPlacement.auto,
      footer = null,
      primary = null,
      secondary = null,
      summary = null;

  /// Null only in [CatchDock.custom].
  final CatchDockAction? primary;
  final CatchDockAction? secondary;

  /// Before the primary: a price, a date, a count. It replaces the secondary
  /// action in a bar or a card.
  final Widget? summary;
  final CatchDockPlacement placement;

  /// Above the actions: a status line such as "Offline · 3 check-ins to
  /// send".
  final Widget? header;

  /// Below the actions: a footnote such as "Free to join, leave anytime".
  final Widget? footer;

  /// [CatchDock.custom]: the controls in place of the actions.
  final Widget? child;

  /// Whether the page over it takes no taps while an action is being done.
  /// False only where the work goes on beside what the person does: a save in
  /// the background, an upload.
  final bool pageWaits;

  /// Whether the page over it waits now.
  bool get holdsPage => pageWaits && CatchActionRow.isBusy(primary, secondary);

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

  void _handleScroll(ScrollNotification notification) =>
      runAfterLayout(this, () => _follow(notification));

  void _follow(ScrollNotification notification) {
    // Only the body counts: not the dock's own scrolling text or controls,
    // and not content the dock is laid out inside and moves with.
    final source = notification.context;
    if (source == null || !source.mounted) return;
    final sender = source.findAncestorStateOfType<ScrollableState>();
    if (sender == null || _scrollsWith(sender) || _contains(source)) return;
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
    final CatchDock(:primary, :secondary, :summary, :child) = widget;
    final place = widget.placementOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final gutter = CatchRootScope.gutterOf(context);
    final screen = _observed ?? CatchScreenScope.maybeOf(context);
    // The page's own ground, or nothing until the page reports it: the
    // scaffold behind the dock then shows through, which is the same colour.
    final ground = screen?.ground;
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
    final primaryButton = primary == null
        ? null
        : CatchPrimaryActionButton(primary);

    if (place == CatchDockPlacement.card) {
      return Padding(
        key: const ValueKey<String>('catch_dock.card'),
        padding: EdgeInsets.fromLTRB(
          gutter,
          CatchSpacing.s3,
          gutter,
          safeBottom + CatchSpacing.s4,
        ),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: GeneratedCatchLayoutTokens.paneLane,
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
                    ?child
                  else if (summary == null)
                    CatchActionRow(
                      primary: primary,
                      secondary: secondary,
                      stacked: true,
                    )
                  else ...[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: CatchSpacing.s2,
                      ),
                      child: summary,
                    ),
                    primaryButton,
                  ],
                  ?footer,
                ],
              ),
            ),
          ),
        ),
      );
    }
    final Widget actions;
    if (primary == null || primaryButton == null) {
      actions = child!;
    } else if (summary != null) {
      // The summary takes its own width, up to half the bar; the primary
      // fills the rest.
      actions = LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: CatchSpacing.micro10,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: CatchSpacing.s2),
                child: summary,
              ),
            ),
            Expanded(child: primaryButton),
          ],
        ),
      );
    } else {
      actions = CatchActionRow(primary: primary, secondary: secondary);
    }
    return DecoratedBox(
      key: const ValueKey<String>('catch_dock.bar'),
      decoration: BoxDecoration(color: ground),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter,
          CatchDockTokens.solidLead,
          gutter,
          safeBottom + CatchSpacing.s2,
        ),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: GeneratedCatchLayoutTokens.paneLane,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.s2,
              children: [?header, actions, ?footer],
            ),
          ),
        ),
      ),
    );
  }
}
