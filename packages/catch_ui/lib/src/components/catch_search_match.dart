import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:flutter/foundation.dart';

/// Whether [typed], already [foldedSearch], starts a word of [item], or the
/// whole of one of its texts.
@internal
bool matchesSearch<T>(CatchSelectionMenuItem<T> item, String typed) =>
    [item.label, ?item.sublabel, ...item.searchTerms]
        .map(foldedSearch)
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

/// [text] as a search reads it: no case and no accents.
@internal
String foldedSearch(String text) => text
    .toLowerCase()
    .split('')
    .map((letter) => _plain[letter] ?? letter)
    .join();
