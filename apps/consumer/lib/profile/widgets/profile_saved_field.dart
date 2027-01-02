import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_tokens/catch_tokens.dart' show CatchFieldTokens;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Saves what changed in the profile. The connected editor builds it from the
/// profile edit controller, which sends one save after another.
@immutable
class ProfileFieldSaver {
  const ProfileFieldSaver({
    required this.saveFields,
    required this.saveFieldsFromLatest,
  });

  /// Saves [UpdateUserProfilePatch] as given.
  final Future<void> Function(UpdateUserProfilePatch patch) saveFields;

  /// Reads the latest saved profile, then saves the patch built from it.
  final Future<void> Function(
    UpdateUserProfilePatch Function(UserProfile latest) buildPatch,
  )
  saveFieldsFromLatest;
}

/// What a control of the profile shows, and how it says that it changed.
typedef ProfileSavedValue<T> = ({
  T value,

  /// Another value typed so far; it is saved once the field is left.
  ValueChanged<T> type,

  /// Another value chosen; it is saved at once.
  ValueChanged<T> pick,

  /// What is wrong with the typed value, once the field was left.
  String? problem,
  CatchTextFieldStatus status,
});

/// One answer of the profile, which saves by itself.
///
/// What is typed stays in its box until it is saved. A pick that fails goes
/// back. Either way the reason stands beside it, with a way to try again.
class ProfileSavedRow<T> extends StatefulWidget {
  const ProfileSavedRow({
    super.key,
    required this.value,
    required this.onSave,
    required this.builder,
    this.clean,
    this.problem,
  });

  /// What the profile has.
  final T value;
  final Future<void> Function(T value) onSave;
  final Widget Function(BuildContext context, ProfileSavedValue<T> saved)
  builder;

  /// Tidies a typed value before it is checked and saved.
  final T Function(T typed)? clean;

  /// Why a typed value can't be saved; null when it can.
  final String? Function(T typed)? problem;

  @override
  State<ProfileSavedRow<T>> createState() => _ProfileSavedRowState<T>();
}

/// A [ProfileSavedRow] that holds a label over its own box.
class ProfileSavedField<T> extends ProfileSavedRow<T> with CatchOutlinedField {
  const ProfileSavedField({
    super.key,
    required super.value,
    required super.onSave,
    required super.builder,
    super.clean,
    super.problem,
  });
}

class _ProfileSavedRowState<T> extends State<ProfileSavedRow<T>> {
  late T _shown = widget.value;

  /// Sent last, or what the profile has.
  late T _sent = widget.value;

  /// Typed since the field was last left.
  bool _typing = false;
  int _saving = 0;

  /// What the profile had when the saves under way began, and what they sent.
  final _ours = <T>[];
  ({Object error, T value, bool picked})? _failed;
  String? _problem;
  CatchTextFieldStatus _status = CatchTextFieldStatus.idle;
  Timer? _savedTimer;

  bool _same(T a, T b) => a is List && b is List ? listEquals(a, b) : a == b;

  @override
  void didUpdateWidget(ProfileSavedRow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // What is typed, on its way or not saved stays.
    if (_typing ||
        _saving > 0 ||
        _problem != null ||
        _failed?.picked == false) {
      return;
    }
    if (!_same(oldWidget.value, widget.value)) {
      _shown = _sent = widget.value;
    }
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
    super.dispose();
  }

  void _type(T value) => setState(() {
    _shown = value;
    _typing = true;
    _failed = null;
    _problem = null;
    if (_status == CatchTextFieldStatus.saved) {
      _status = CatchTextFieldStatus.idle;
    }
  });

  void _onFocus(bool focused) {
    if (focused || !_typing) return;
    _typing = false;
    final value = widget.clean?.call(_shown) ?? _shown;
    setState(() {
      _shown = value;
      _problem = widget.problem?.call(value);
    });
    if (_problem == null && !_same(value, _sent)) _save(value);
  }

  Future<void> _save(T value, {bool picked = false}) async {
    _savedTimer?.cancel();
    if (_saving == 0) {
      _ours
        ..clear()
        ..add(widget.value);
    }
    _ours.add(value);
    setState(() {
      _shown = _sent = value;
      _failed = null;
      _saving++;
      _status = CatchTextFieldStatus.saving;
    });
    Object? error;
    final app = Navigator.maybeOf(context, rootNavigator: true);
    try {
      // provider-graph: ownership-widget-async-callback:_ProfileSavedRowState._save:await:widget.onSave watch CAT156 -- ProfileEditController sends the save and queues it behind the others. The row holds only what is typed, whether it is on its way and why it failed, all of which end with the page.
      await widget.onSave(value);
    } on Object catch (failure) {
      error = failure;
    }
    if (!mounted) {
      // The page is closed, so only the app is left to say it.
      if (error != null && app != null && app.mounted) {
        showCatchNoticeError(
          app.context,
          writeFailure(error),
          title: app.context.l10n.profileAnswerNotSaved,
          errorContext: AppErrorContext.profile,
        );
      }
      return;
    }
    _saving--;
    // A newer value is on its way, and it says how it went.
    if (_saving > 0) return;
    setState(() {
      _status = error != null || _typing
          ? CatchTextFieldStatus.idle
          : CatchTextFieldStatus.saved;
      if (error == null) {
        // The profile changed some other way meanwhile, as when a prompt over
        // this one went.
        if (!_typing && !_ours.any((ours) => _same(ours, widget.value))) {
          _shown = _sent = widget.value;
        }
        return;
      }
      _sent = widget.value;
      // What is typed since then is saved next, and says how that went.
      if (_typing) return;
      _failed = (error: error, value: value, picked: picked);
      if (picked) _shown = widget.value;
    });
    if (_status != CatchTextFieldStatus.saved) return;
    _savedTimer = Timer(CatchFieldTokens.savedStatusHold, () {
      if (mounted) setState(() => _status = CatchTextFieldStatus.idle);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final control = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocus,
      child: widget.builder(context, (
        value: _shown,
        type: _type,
        pick: (value) => _save(value, picked: true),
        problem: _problem,
        status: _status,
      )),
    );
    final notice = switch (_failed) {
      null => null,
      final failed => CatchNotice.inline(
        tone: CatchNoticeTone.danger,
        title: l10n.profileAnswerNotSaved,
        body: appErrorMessage(
          failed.error,
          l10n: l10n,
          context: AppErrorContext.profile,
        ),
        actions: [
          CatchNoticeAction(
            label: l10n.sharedActionTryAgain,
            onPressed: () => _save(failed.value, picked: failed.picked),
          ),
        ],
      ),
    };
    // Under a field's box, and over a row of a list.
    return CatchStack(
      children: widget is CatchOutlinedField
          ? [control, ?notice]
          : [?notice, control],
    );
  }
}
