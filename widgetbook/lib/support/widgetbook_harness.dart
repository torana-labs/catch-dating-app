import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';

import 'widgetbook_frame.dart';

const widgetbookCatalogScrollKey = ValueKey<String>(
  'widgetbook-catalog-scroll',
);
const widgetbookCatalogContentKey = ValueKey<String>(
  'widgetbook-catalog-content',
);

/// Shared catalog canvas. The reference cases retain their production widgets
/// and state cards; only their repeated outer frame moves here.
class WidgetbookCatalogFrame extends StatelessWidget {
  const WidgetbookCatalogFrame({
    super.key,
    required this.title,
    required this.catalogId,
    required this.children,
  });

  final String title;
  final String catalogId;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    return ColoredBox(
      color: tokens.bg,
      child: SingleChildScrollView(
        key: widgetbookCatalogScrollKey,
        child: Padding(
          key: widgetbookCatalogContentKey,
          padding: const EdgeInsets.all(CatchSpacing.s5),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: CatchTextStyles.headline(context)),
                  gapH4,
                  CatchMetadataText(catalogId, color: tokens.ink3),
                  gapH20,
                  for (final child in children) ...[
                    child,
                    if (child != children.last) gapH16,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared review viewport for device-sized and bottom-aligned sheet cases.
///
/// The production widget still owns its responsive geometry. This frame owns
/// only the bounded catalog canvas, review border and clipping.
class WidgetbookViewportFrame extends StatelessWidget {
  const WidgetbookViewportFrame.device({
    super.key,
    required this.size,
    required this.child,
  }) : _sheet = false,
       _constrainWidth = false,
       _scaled = false;

  /// Lays the child out as a window of [size], then scales the whole frame
  /// down to fit the canvas.
  ///
  /// The child reads [size] from its MediaQuery, so a desktop layout keeps
  /// its expanded form even when the catalog canvas is phone-wide.
  const WidgetbookViewportFrame.scaledDevice({
    super.key,
    required this.size,
    required this.child,
  }) : _sheet = false,
       _constrainWidth = false,
       _scaled = true;

  /// Uses the requested width as an upper bound while retaining fixed height.
  const WidgetbookViewportFrame.constrainedDevice({
    super.key,
    required this.size,
    required this.child,
  }) : _sheet = false,
       _constrainWidth = true,
       _scaled = false;

  const WidgetbookViewportFrame.sheet({
    super.key,
    required this.size,
    required this.child,
  }) : _sheet = true,
       _constrainWidth = false,
       _scaled = false;

  /// Bottom-aligns a sheet while allowing the preview to use its natural width.
  const WidgetbookViewportFrame.constrainedSheet({
    super.key,
    required this.size,
    required this.child,
  }) : _sheet = true,
       _constrainWidth = true,
       _scaled = false;

  final Size size;
  final Widget child;
  final bool _sheet;
  final bool _constrainWidth;
  final bool _scaled;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final radius = BorderRadius.circular(CatchRadius.lg);
    final frame = DecoratedBox(
      decoration: BoxDecoration(
        color: _sheet ? tokens.bg : tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: _constrainWidth ? null : size.width,
          height: size.height,
          child: _sheet
              ? Align(alignment: Alignment.bottomCenter, child: child)
              : _scaled
              ? MediaQuery(
                  data: MediaQuery.of(context).copyWith(size: size),
                  child: child,
                )
              : child,
        ),
      ),
    );
    if (_scaled) {
      // Sized to the scaled frame, so the canvas keeps no empty band.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s5),
        child: Center(
          heightFactor: 1,
          child: FittedBox(fit: BoxFit.scaleDown, child: frame),
        ),
      );
    }
    return Center(
      child: _constrainWidth
          ? ConstrainedBox(
              constraints: BoxConstraints(maxWidth: size.width),
              child: frame,
            )
          : frame,
    );
  }
}

/// Shared provider boundary for catalog fixtures.
///
/// Feature-owned repositories, clocks, routers and fakes remain authored by
/// each case; this utility only removes the repeated ProviderScope shell.
class WidgetbookFixtureScope extends StatelessWidget {
  const WidgetbookFixtureScope({
    super.key,
    required this.overrides,
    required this.child,
  });

  final List<Override> overrides;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(overrides: overrides, child: child);
  }
}

/// Provides real Widgetbook knob state below the test's existing Catch theme.
/// App, locale, media-query and provider ownership stay with the caller.
class WidgetbookCaseScope extends StatefulWidget {
  const WidgetbookCaseScope({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<WidgetbookCaseScope> createState() => _WidgetbookCaseScopeState();
}

class _WidgetbookCaseScopeState extends State<WidgetbookCaseScope> {
  final _state = WidgetbookState(
    root: WidgetbookRoot(children: []),
    previewMode: true,
  );

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetbookScope(
    state: _state,
    child: WidgetbookThemeBrightness(child: Builder(builder: widget.builder)),
  );
}

/// Owns the lifetime of a text controller used by a catalog case.
class WidgetbookTextControllerScope extends StatefulWidget {
  const WidgetbookTextControllerScope({
    super.key,
    required this.initialText,
    required this.builder,
  });

  final String initialText;
  final Widget Function(BuildContext, TextEditingController) builder;

  @override
  State<WidgetbookTextControllerScope> createState() =>
      _WidgetbookTextControllerScopeState();
}

class _WidgetbookTextControllerScopeState
    extends State<WidgetbookTextControllerScope> {
  late final _controller = TextEditingController(text: widget.initialText);

  @override
  void didUpdateWidget(covariant WidgetbookTextControllerScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialText != widget.initialText) {
      _controller.text = widget.initialText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// Opens a catalog menu after its production anchor has completed layout.
class WidgetbookOpenMenuScope extends StatefulWidget {
  const WidgetbookOpenMenuScope({super.key, required this.builder});

  final Widget Function(BuildContext, MenuController) builder;

  @override
  State<WidgetbookOpenMenuScope> createState() =>
      _WidgetbookOpenMenuScopeState();
}

class _WidgetbookOpenMenuScopeState extends State<WidgetbookOpenMenuScope> {
  final _controller = MenuController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
