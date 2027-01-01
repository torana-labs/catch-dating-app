// catch_ui: internal
import 'package:flutter/widgets.dart';

/// How many lines a field's label, value or help may take.
///
/// At the usual text sizes that is [lines], then an ellipsis. Above 1.3 it is
/// as many as the words need, because a person who reads large text has to be
/// able to read all of it.
({int? maxLines, TextOverflow? overflow}) catchFieldTextLines(
  BuildContext context,
  int? lines,
) => lines == null || MediaQuery.textScalerOf(context).scale(1) > 1.3
    ? (maxLines: null, overflow: null)
    : (maxLines: lines, overflow: TextOverflow.ellipsis);
