import 'dart:async';

import 'package:catch_platform/drafts/form_draft_store.dart';
import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'form_draft_controller.g.dart';

/// The draft of one form: what this device kept from last time, and a way to
/// keep what is typed now. A device that cannot keep it leaves the form as
/// it was before there were drafts, and logs why.
///
/// [form] names the form and what it is about, such as the event a message
/// goes to, so two of them never share a draft.
@Riverpod(retry: noAutomaticRetry)
class FormDraftController extends _$FormDraftController {
  late FormDraftStore _store;
  late ErrorLogger _logger;
  String? _account;
  Timer? _timer;
  Map<String, Object?>? _next;

  @override
  Future<Map<String, Object?>?> build(String form) async {
    // Closing the form keeps what the pause was still waiting for.
    ref.onDispose(() {
      if (_timer?.isActive ?? false) unawaited(_write());
    });
    _logger = ref.watch(errorLoggerProvider);
    _store = ref.watch(formDraftStoreProvider);
    final account = _account = ref.watch(firebaseAuthProvider).currentUser?.uid;
    if (account == null) return null;
    try {
      return await _store.load(account: account, form: form);
    } on Object catch (error, stackTrace) {
      _log(error, stackTrace, 'read a form draft');
      return null;
    }
  }

  /// Keeps [values] once the typing pauses. Null keeps nothing: the form is
  /// as it was before anyone typed.
  void keep(Map<String, Object?>? values) {
    if (_account == null) return;
    _next = values;
    _timer?.cancel();
    _timer = Timer(CatchMotion.searchDebounce, () => unawaited(_write()));
  }

  /// Takes the draft off this device: it was sent or saved, or thrown away.
  /// It works after the form has closed too, for a send that finishes later.
  Future<void> drop() {
    _next = null;
    return _write();
  }

  /// Takes [sent] out of what is kept and leaves everything else, for a send
  /// that ends after its form has closed: by then the form may be open again,
  /// with other words typed into it.
  Future<void> forget(Map<String, Object?> sent) async {
    final account = _account;
    if (account == null || sent.isEmpty) return;
    try {
      final kept = await _store.load(account: account, form: form);
      if (kept == null) return;
      final left = {
        for (final MapEntry(:key, :value) in kept.entries)
          if (!sent.containsKey(key) || sent[key] != value) key: value,
      };
      if (left.length == kept.length) return;
      await (left.isEmpty
          ? _store.remove(account: account, form: form)
          : _store.save(account: account, form: form, values: left));
    } on Object catch (error, stackTrace) {
      _log(error, stackTrace, 'keep a form draft');
    }
  }

  Future<void> _write() async {
    _timer?.cancel();
    final account = _account;
    if (account == null) return;
    final values = _next;
    try {
      await (values == null
          ? _store.remove(account: account, form: form)
          : _store.save(account: account, form: form, values: values));
    } on Object catch (error, stackTrace) {
      _log(error, stackTrace, 'keep a form draft');
    }
  }

  void _log(Object error, StackTrace stackTrace, String action) => logAppError(
    error,
    stackTrace: stackTrace,
    context: AppErrorContext(
      operation: AppOperation.localPersistence,
      action: action,
      resource: 'form_drafts',
    ),
    logError: _logger,
  );
}
