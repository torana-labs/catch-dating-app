import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:flutter/widgets.dart';

/// Says over the whole app that something failed once the page or sheet it was
/// pressed on is gone: nothing else is left to say it in, and the host still
/// has to know. [root] is read before the wait.
void sayHostPeopleFailure(
  NavigatorState? root,
  Object error,
  AppErrorContext errorContext,
) {
  if (root == null || !root.mounted) return;
  showCatchNoticeError(
    root.context,
    writeFailure(error),
    errorContext: errorContext,
  );
}

/// A sheet that stays open while it saves: it closes once that worked, and
/// else says why over its button, with everything typed still there.
mixin HostPeopleSheetSaving<W extends StatefulWidget> on State<W> {
  Object? _failure;

  /// The save is on its way.
  bool get saving => _saving;
  bool _saving = false;

  /// Why the last save did not go through, for the sheet's `error`.
  String? get saveError => switch (_failure) {
    final failure? => appErrorMessage(
      failure,
      l10n: context.l10n,
      context: AppErrorContext.organizer,
    ),
    null => null,
  };

  /// The same in the sheet's own [words], unless the save may have gone
  /// through.
  String? saveErrorSaying(String words) => switch (_failure) {
    null => null,
    final failure when isUnconfirmedWrite(failure) => saveError,
    _ => words,
  };

  /// Runs [write], then closes the sheet with the [result] of what it saved.
  Future<void> save<T>(
    Future<T> Function() write, {
    Object? Function(T saved)? result,
  }) async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    setState(() {
      _saving = true;
      _failure = null;
    });
    Object? failure;
    Object? closeWith;
    try {
      // provider-graph: ownership-widget-async-callback:HostPeopleSheetSaving.save:await:write watch CAT156 -- The page runs the write as a mutation; the sheet holds only its busy flag and why it failed.
      closeWith = result?.call(await write());
    } on Object catch (error) {
      failure = writeFailure(error);
    }
    // Swiped away meanwhile, so a pop would take the page under it.
    final open = mounted && (route?.isCurrent ?? true);
    if (mounted) {
      setState(() {
        _saving = false;
        _failure = failure;
      });
    }
    if (failure == null) {
      if (open) navigator.pop(closeWith);
    } else if (!open) {
      sayHostPeopleFailure(navigator, failure, AppErrorContext.organizer);
    }
  }
}
