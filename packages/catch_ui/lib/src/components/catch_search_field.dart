import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_contract_field_policy.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_search_field_copy.dart';
import 'package:catch_ui/src/components/catch_search_field_mode.dart';
import 'package:catch_ui/src/components/catch_search_field_status.dart';
import 'package:catch_ui/src/components/catch_search_filter_button.dart';
import 'package:catch_ui/src/components/catch_toolbar_metrics.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:material_ui/material_ui.dart';

/// The search of one list: a rounded box like every other field, with a search
/// glyph and a clear button once there is text.
///
/// When the list can be filtered, the field ends in a grey filter button
/// ([onFilter]), drawn like the dial code inside a phone field. The button
/// takes its words from [copy] and counts the filters that are on
/// ([filterCount]); the caller opens the choices.
class CatchSearchField extends StatefulWidget {
  /// Full interactive line box shared with the top-bar slot owner.
  static double heightFor(
    BuildContext context, {
    double visualExtent = CatchIconAction.navSize,
  }) {
    final minimum = CatchIconAction.targetExtentFor(visualExtent);
    final style = CatchTextStyles.bodyM(context);
    final lineBox =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) *
            (style.height ?? 1) +
        CatchSpacing.s4;
    return lineBox > minimum ? lineBox : minimum;
  }

  const CatchSearchField({
    super.key,
    required this.copy,
    this.value = '',
    this.contract,
    this.contractExemption,
    this.placeholder,
    this.onChanged,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onFocusChanged,
    this.semanticLabel,
    this.onFilter,
    this.filterCount = 0,
  }) : mode = CatchSearchFieldMode.field,
       status = CatchSearchFieldStatus.expanded,
       progress = null,
       maxWidth = null,
       onOpenSearch = null,
       onCloseSearch = null,
       tooltip = null,
       collapsedExtent = CatchIconAction.navSize;

  /// Search chrome that morphs between a compact trigger and a full field.
  ///
  /// [onCloseSearch] belongs only to this transient mode, so fixed browse
  /// fields cannot accidentally render a close icon while empty.
  const CatchSearchField.expanding({
    super.key,
    required this.copy,
    this.value = '',
    this.contract,
    this.contractExemption,
    this.placeholder,
    this.onChanged,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onFocusChanged,
    this.semanticLabel,
    this.status = CatchSearchFieldStatus.expanded,
    this.progress,
    this.maxWidth,
    this.onOpenSearch,
    this.onCloseSearch,
    this.tooltip,
    this.collapsedExtent = CatchToolbarMetrics.visualExtent,
  }) : mode = CatchSearchFieldMode.expanding,
       onFilter = null,
       filterCount = 0;

  final CatchSearchFieldCopy copy;
  final String value;
  final CatchContractFieldConstraints? contract;

  /// @public the field-contract lint reads it where the field is built.
  final String? contractExemption;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<bool>? onFocusChanged;
  final String? semanticLabel;
  final CatchSearchFieldMode mode;
  final CatchSearchFieldStatus status;
  final double? progress;
  final double? maxWidth;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onCloseSearch;
  final String? tooltip;

  /// Visual trigger request, clamped to the platform target when allocated.
  final double collapsedExtent;

  /// Opens the filters of the list this field searches; null draws no
  /// filter button. Field mode only.
  final VoidCallback? onFilter;

  /// How many filters are on; zero draws no count.
  final int filterCount;

  @override
  State<CatchSearchField> createState() => _CatchSearchFieldState();
}

class _CatchSearchFieldState extends State<CatchSearchField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant CatchSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    widget.onFocusChanged?.call(_focusNode.hasFocus);
    setState(() {});
  }

  void _handleSubmitted(String value) {
    widget.onSubmitted?.call(value);
    _focusNode.unfocus();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
    _focusNode.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final placeholder = widget.placeholder ?? widget.copy.searchLabel;
    final foreground = t.ink;
    final mutedForeground = t.ink3;
    // In Host the field reads at the size of the Filter button at its end, as
    // every other field does. In a bar, and in the guest app, it keeps the
    // body size.
    TextStyle textStyle(Color color) =>
        widget.mode == CatchSearchFieldMode.field &&
            CatchRootScope.registerOf(context) == CatchRegister.quiet
        ? CatchTextStyles.fieldRowValue(context, color: color)
        : CatchTextStyles.bodyM(context, color: color);
    final textInput = CatchTextInput(
      controller: _controller,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      status: widget.enabled
          ? CatchTextInputStatus.enabled
          : CatchTextInputStatus.disabled,
      textInputAction: widget.textInputAction,
      inputFormatters: CatchContractFieldPolicy.effectiveInputFormatters(
        widget.contract,
        null,
      ),
      onChanged: widget.onChanged,
      onSubmitted: _handleSubmitted,
      onTapOutside: (_) => _focusNode.unfocus(),
      style: textStyle(widget.enabled ? foreground : mutedForeground),
      cursorColor: t.primary,
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        fillColor: Colors.transparent,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        hintText: placeholder,
        hintStyle: textStyle(mutedForeground),
      ),
    );

    if (widget.mode != CatchSearchFieldMode.field) {
      final targetProgress =
          widget.progress ??
          (widget.status == CatchSearchFieldStatus.expanded ? 1.0 : 0.0);
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(end: targetProgress),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : CatchMotion.base,
        curve: CatchMotion.standardCurve,
        builder: (context, progress, _) => LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth =
                widget.maxWidth ??
                (constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : CatchIconAction.targetExtentFor(widget.collapsedExtent));
            final tooltip = widget.tooltip ?? widget.copy.searchLabel;
            final clampedProgress = progress.clamp(0.0, 1.0);
            final collapsedExtent = CatchIconAction.targetExtentFor(
              widget.collapsedExtent,
            );
            final expandedHeight = CatchSearchField.heightFor(
              context,
              visualExtent: widget.collapsedExtent,
            );
            final width =
                widget.collapsedExtent +
                ((maxWidth - widget.collapsedExtent) * clampedProgress);
            final fieldHeight =
                widget.collapsedExtent +
                (expandedHeight - widget.collapsedExtent) * clampedProgress;
            final targetWidth =
                collapsedExtent +
                ((maxWidth - collapsedExtent) * clampedProgress);
            final targetHeight = fieldHeight < collapsedExtent
                ? collapsedExtent
                : fieldHeight;
            final fieldOpacity = ((clampedProgress - 0.12) / 0.88).clamp(
              0.0,
              1.0,
            );
            final iconOpacity = (1 - (clampedProgress / 0.42)).clamp(0.0, 1.0);
            final fieldInteractive = clampedProgress > 0.72;
            final collapsedInteractive = clampedProgress < 0.08;
            final radius = BorderRadius.circular(CatchControlMetrics.radius);
            if (fieldInteractive &&
                widget.autofocus &&
                widget.enabled &&
                !_focusNode.hasFocus) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted || !widget.enabled || _focusNode.hasFocus) return;
                _focusNode.requestFocus();
              });
            }

            return Align(
              alignment: Alignment.centerRight,
              widthFactor: 1,
              heightFactor: 1,
              child: Semantics(
                button: collapsedInteractive,
                label: collapsedInteractive
                    ? (widget.semanticLabel ?? tooltip)
                    : null,
                enabled: collapsedInteractive ? widget.enabled : null,
                excludeSemantics: collapsedInteractive,
                onTap: collapsedInteractive && widget.enabled
                    ? widget.onOpenSearch
                    : null,
                // The room around the button opens it too; the button itself
                // shows the press.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: collapsedInteractive && widget.enabled
                      ? widget.onOpenSearch
                      : null,
                  excludeFromSemantics: true,
                  child: SizedBox(
                    width: targetWidth,
                    height: targetHeight,
                    child: Center(
                      child: CatchPaintSurface(
                        width: width,
                        height: fieldHeight,
                        borderRadius: radius,
                        borderSpec: _focusNode.hasFocus
                            ? CatchBorder.resolve(t, CatchBorderRole.focus)
                            : CatchBorder.interactive(
                                t,
                                widget.enabled
                                    ? CatchInteractiveBorderState.resting
                                    : CatchInteractiveBorderState.disabled,
                              ),
                        backgroundColor: t.surface,
                        padding: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        duration: Duration.zero,
                        child: Material(
                          color: Colors.transparent,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (clampedProgress > 0)
                                IgnorePointer(
                                  ignoring: !fieldInteractive,
                                  child: ExcludeSemantics(
                                    excluding: !fieldInteractive,
                                    child: Opacity(
                                      opacity: fieldOpacity,
                                      child: OverflowBox(
                                        alignment: Alignment.centerLeft,
                                        minWidth: maxWidth,
                                        maxWidth: maxWidth,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            left: CatchSpacing.s3,
                                            right: CatchSpacing.s1,
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                CatchIcons.search,
                                                size: CatchLayout
                                                    .searchFieldIconSize,
                                                color: mutedForeground,
                                              ),
                                              const SizedBox(
                                                width: CatchLayout
                                                    .searchFieldIconGap,
                                              ),
                                              Expanded(child: textInput),
                                              ValueListenableBuilder<
                                                TextEditingValue
                                              >(
                                                valueListenable: _controller,
                                                builder: (context, value, _) {
                                                  final isEmpty =
                                                      value.text.isEmpty;
                                                  final icon = isEmpty
                                                      ? CatchIcons.close
                                                      : CatchIcons.clear;
                                                  final tooltip = isEmpty
                                                      ? widget
                                                            .copy
                                                            .closeSearchLabel
                                                      : widget.copy
                                                            .clearTooltip(
                                                              placeholder,
                                                            );
                                                  final onPressed = isEmpty
                                                      ? widget.onCloseSearch
                                                      : _clear;
                                                  if (isEmpty &&
                                                      onPressed == null) {
                                                    return SizedBox(
                                                      width: CatchIconAction.targetExtentFor(
                                                        CatchLayout
                                                            .searchFieldClearSize,
                                                      ),
                                                    );
                                                  }

                                                  return CatchIconAction(
                                                    size: CatchLayout
                                                        .searchFieldClearSize,
                                                    variant:
                                                        CatchIconActionVariant
                                                            .plain,
                                                    tooltip: tooltip,
                                                    onPressed: widget.enabled
                                                        ? onPressed
                                                        : null,
                                                    child: Icon(
                                                      icon,
                                                      size: CatchLayout
                                                          .searchFieldClearIconSize,
                                                      color: mutedForeground,
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              IgnorePointer(
                                ignoring: !collapsedInteractive,
                                child: ExcludeSemantics(
                                  excluding: !collapsedInteractive,
                                  child: Opacity(
                                    opacity: iconOpacity,
                                    child: CatchPressSurface(
                                      onTap: widget.enabled
                                          ? widget.onOpenSearch
                                          : null,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: radius,
                                      ),
                                      child: Tooltip(
                                        message: tooltip,
                                        excludeFromSemantics: true,
                                        child: Semantics(
                                          button: true,
                                          enabled: widget.enabled,
                                          label:
                                              widget.semanticLabel ?? tooltip,
                                          child: Center(
                                            child: Icon(
                                              CatchIcons.search,
                                              size: CatchIconSize.md,
                                              color: foreground,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    final onFilter = widget.onFilter;
    final searchParts = <Widget>[
      Icon(
        CatchIcons.search,
        size: CatchLayout.searchFieldIconSize,
        color: mutedForeground,
      ),
      const SizedBox(width: CatchLayout.searchFieldIconGap),
      Expanded(child: textInput),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          if (value.text.isEmpty) {
            if (onFilter != null) {
              return const SizedBox(width: CatchSpacing.s2);
            }
            return SizedBox(
              width: CatchIconAction.targetExtentFor(
                CatchLayout.searchFieldClearSize,
              ),
            );
          }

          return CatchIconAction(
            size: CatchLayout.searchFieldClearSize,
            variant: CatchIconActionVariant.plain,
            tooltip: widget.copy.clearTooltip(placeholder),
            onPressed: widget.enabled ? _clear : null,
            child: Icon(
              CatchIcons.clear,
              size: CatchLayout.searchFieldClearIconSize,
              color: mutedForeground,
            ),
          );
        },
      ),
    ];

    return Semantics(
      label: widget.semanticLabel ?? placeholder,
      textField: true,
      child: CatchControlSurface(
        status: _focusNode.hasFocus
            ? CatchControlSurfaceStatus.focused
            : CatchControlSurfaceStatus.resting,

        size: CatchControlSurfaceSize.compact,
        tone: CatchControlSurfaceTone.raised,
        enabled: widget.enabled,

        padding: EdgeInsets.only(
          left: CatchSpacing.s4,
          right: onFilter == null
              ? CatchSpacing.s2
              : CatchComponentLayout.searchFieldFilterInset,
        ),
        child: onFilter == null
            ? Row(children: searchParts)
            : LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    ...searchParts,
                    CatchSearchFilterButton(
                      label: widget.copy.filterLabel,
                      semanticLabel: widget.filterCount == 0
                          ? null
                          : widget.copy.filterCountLabel(widget.filterCount),
                      count: widget.filterCount,
                      // The name being searched keeps at least half the
                      // field: large text leaves the button its glyph and
                      // count.
                      glyphOnly:
                          CatchSearchFilterButton.widthOf(
                            context,
                            label: widget.copy.filterLabel,
                            count: widget.filterCount,
                          ) >
                          constraints.maxWidth / 2,
                      onPressed: widget.enabled ? onFilter : null,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
