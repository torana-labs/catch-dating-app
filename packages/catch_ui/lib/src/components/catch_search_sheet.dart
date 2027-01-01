import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_menu_row.dart';
import 'package:catch_ui/src/components/catch_search_field.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:material_ui/material_ui.dart';

/// Picks one from a list too long to read: countries, time zones, currencies.
/// A short list is a `CatchSelectionSheet`.
///
/// The search stays above the list. Before anything is typed, [pinned] and the
/// chosen one sit in a box of their own over the rest. Typing keeps what has a
/// word starting with the text, in its label, its sublabel or its search
/// terms; accents and case don't matter.
class CatchSearchSheet<T> extends StatefulWidget {
  const CatchSearchSheet({
    super.key,
    required this.title,
    this.searchHint,
    this.noMatches,
    required this.items,
    required this.value,
    this.pinned = const [],
    this.actions = const [],
  });

  final String title;

  /// The search line's hint, such as "Search countries"; null says "Search".
  final String? searchHint;

  /// Said when nothing matches, such as "No country matches"; null says "No
  /// matches".
  final String? noMatches;
  final List<CatchSelectionMenuItem<T>> items;

  /// The chosen one, which carries the check.
  final T? value;

  /// The few most people want, in the order they are shown.
  final List<T> pinned;

  /// What else can be done, such as "Clear", under the chosen one rather than
  /// at the end of a long list.
  final List<CatchSelectionMenuItem<T>> actions;

  @override
  State<CatchSearchSheet<T>> createState() => _CatchSearchSheetState<T>();
}

class _CatchSearchSheetState<T> extends State<CatchSearchSheet<T>> {
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() => _query = query);
    // The best match is the first one, so it must not be scrolled away.
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  List<CatchMenuRow<T>> _rows(
    Iterable<CatchSelectionMenuItem<T>> items, {
    CatchMenuItemVariant variant = CatchMenuItemVariant.choice,
  }) => [
    for (final item in items)
      CatchMenuRow<T>.sheet(
        key: ValueKey<Object?>(item.value),
        item: CatchMenuItem<T>(
          value: item.value,
          label: item.label,
          sublabel: item.sublabel,
          icon: item.icon,
          selected: item.value == widget.value,
          enabled: item.enabled,
          variant: variant,
        ),
        onSelected: (picked, _) {
          if (picked != widget.value) catchSelectionHaptic();
          Navigator.of(context).pop(picked);
        },
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final byValue = {for (final item in widget.items) item.value: item};
    final first = <T>{
      ...widget.pinned,
      ?widget.value,
    }.where(byValue.containsKey);
    final typed = _folded(_query.trim());
    final pinned = [for (final value in first) byValue[value]!];
    final rest = widget.items.where((item) => !first.contains(item.value));
    final media = MediaQuery.of(context);
    return CatchSheet.page(
      title: widget.title,
      child: Column(
        children: [
          Padding(
            padding: CatchInsets.pageHorizontal.copyWith(
              bottom: CatchSpacing.s3,
            ),
            child: CatchSearchField(
              value: _query,
              placeholder: widget.searchHint,
              onChanged: _search,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: CatchInsets.pageHorizontal.copyWith(
                bottom:
                    CatchSpacing.s5 +
                    math.max(media.viewInsets.bottom, media.viewPadding.bottom),
              ),
              child: RepaintBoundary(
                child: typed.isEmpty
                    ? CatchStack(
                        gap: CatchStackGap.g16,
                        children: [
                          if (pinned.isNotEmpty)
                            CatchSection(
                              key: const ValueKey('catch-search-sheet-pinned'),
                              children: _rows(pinned),
                            ),
                          if (widget.actions.isNotEmpty)
                            CatchSection(
                              key: const ValueKey('catch-search-sheet-actions'),
                              children: _rows(
                                widget.actions,
                                variant: CatchMenuItemVariant.action,
                              ),
                            ),
                          CatchSection(
                            key: const ValueKey('catch-search-sheet-list'),
                            children: _rows(rest),
                          ),
                        ],
                      )
                    : CatchSection(
                        key: const ValueKey('catch-search-sheet-matches'),
                        empty:
                            widget.noMatches ??
                            CatchCopyScope.of(context).noMatches,
                        children: _rows(
                          [
                            ...pinned,
                            ...rest,
                          ].where((item) => _matches(item, typed)),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<T?> showCatchSearchSheet<T>({
  required BuildContext context,
  required String title,
  String? searchHint,
  String? noMatches,
  required List<CatchSelectionMenuItem<T>> items,
  required T? value,
  List<T> pinned = const [],
}) => showCatchBottomSheet<T>(
  context: context,
  builder: (_) => CatchSearchSheet<T>(
    title: title,
    searchHint: searchHint,
    noMatches: noMatches,
    items: items,
    value: value,
    pinned: pinned,
  ),
);

/// Whether [typed] starts a word of [item], or the whole of one of its texts.
bool _matches<T>(CatchSelectionMenuItem<T> item, String typed) =>
    [item.label, ?item.sublabel, ...item.searchTerms]
        .map(_folded)
        .any(
          (text) =>
              text.startsWith(typed) ||
              _wordStarts
                  .allMatches(text)
                  .any((word) => text.startsWith(typed, word.end)),
        );

final _wordStarts = RegExp(r"[\s,()/_&’'.+-]+");

const _accents = {
  'a': 'áàâäãåā',
  'c': 'çćč',
  'e': 'éèêëēė',
  'i': 'íìîïīı',
  'n': 'ñń',
  'o': 'óòôöõøō',
  's': 'śš',
  'u': 'úùûüū',
  'y': 'ýÿ',
  'z': 'žźż',
};

final _plain = {
  for (final MapEntry(key: letter, value: accented) in _accents.entries)
    for (final character in accented.split('')) character: letter,
};

String _folded(String text) => text
    .toLowerCase()
    .split('')
    .map((letter) => _plain[letter] ?? letter)
    .join();
