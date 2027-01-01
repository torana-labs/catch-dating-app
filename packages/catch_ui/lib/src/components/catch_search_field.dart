import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_contract_field_policy.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_search_field_copy.dart';
import 'package:catch_ui/src/components/catch_search_filter_button.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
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
    this.copy,
    this.value = '',
    this.contract,
    this.contractExemption,
    this.placeholder,
    this.onChanged,
    this.semanticLabel,
    this.onFilter,
    this.filterCount = 0,
  });

  /// Words for this search alone; null says what the app's scope says.
  final CatchSearchFieldCopy? copy;
  final String value;
  final CatchContractFieldConstraints? contract;

  /// @public the field-contract lint reads it where the field is built.
  final String? contractExemption;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final String? semanticLabel;

  /// Opens the filters of the list this field searches; null draws no
  /// filter button.
  final VoidCallback? onFilter;

  /// How many filters are on; zero draws no count.
  final int filterCount;

  @override
  State<CatchSearchField> createState() => _CatchSearchFieldState();
}

class _CatchSearchFieldState extends State<CatchSearchField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  CatchSearchFieldCopy get _copy =>
      widget.copy ?? CatchCopyScope.of(context).search;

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
    setState(() {});
  }

  void _handleSubmitted(String value) {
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
    final placeholder = widget.placeholder ?? _copy.searchLabel;
    final mutedForeground = t.ink3;
    // In Host the field reads at the size of the Filter button at its end, as
    // every other field does. In a bar, and in the guest app, it keeps the
    // body size.
    TextStyle textStyle(Color color) =>
        CatchRootScope.registerOf(context) == CatchRegister.quiet
        ? CatchTextStyles.fieldRowValue(context, color: color)
        : CatchTextStyles.bodyM(context, color: color);
    final textInput = CatchTextInput(
      controller: _controller,
      focusNode: _focusNode,
      textInputAction: TextInputAction.done,
      inputFormatters: CatchContractFieldPolicy.effectiveInputFormatters(
        widget.contract,
        null,
      ),
      onChanged: widget.onChanged,
      onSubmitted: _handleSubmitted,
      onTapOutside: (_) => _focusNode.unfocus(),
      style: textStyle(t.ink),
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
            tooltip: _copy.clearTooltip(placeholder),
            onPressed: _clear,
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
                      label: _copy.filterLabel,
                      semanticLabel: widget.filterCount == 0
                          ? null
                          : _copy.filterCountLabel(widget.filterCount),
                      count: widget.filterCount,
                      // The name being searched keeps at least half the
                      // field: large text leaves the button its glyph and
                      // count.
                      glyphOnly:
                          CatchSearchFilterButton.widthOf(
                            context,
                            label: _copy.filterLabel,
                            count: widget.filterCount,
                          ) >
                          constraints.maxWidth / 2,
                      onPressed: onFilter,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
