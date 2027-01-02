// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Marks what is built inside a sheet, under the sheet's own title. A section
/// heading there is as large as the rows it heads, in secondary ink, whatever
/// the register, so it is never larger than that title.
///
/// `CatchSheet` sets it, except for a page sheet: that one holds a whole
/// record, such as a profile, and reads as a page.
class CatchSheetScope extends InheritedWidget {
  const CatchSheetScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchSheetScope>() != null;

  @override
  bool updateShouldNotify(CatchSheetScope oldWidget) => false;
}
