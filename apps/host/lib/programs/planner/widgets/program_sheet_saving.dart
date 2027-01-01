import 'package:flutter/widgets.dart';

/// A planner sheet that stays open while it saves. It closes with what it saved
/// once that worked, and else says why over its button, with everything typed
/// still there.
mixin HostProgramSheetSaving<W extends StatefulWidget> on State<W> {
  /// The save is on its way.
  bool get saving => _saving;
  bool _saving = false;

  /// Why the last save did not go through, for the sheet's `error`.
  String? get saveError => _saveError;
  String? _saveError;

  /// Runs [write], which answers null or why it failed, then closes the sheet
  /// with [result].
  Future<void> save<T>(T result, Future<String?> Function() write) async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final error = await write();
    // Swiped away meanwhile, so a pop would take the page under it.
    final open = mounted && (route?.isCurrent ?? true);
    if (mounted) {
      setState(() {
        _saving = false;
        _saveError = error;
      });
    }
    if (open && error == null) navigator.pop(result);
  }
}
