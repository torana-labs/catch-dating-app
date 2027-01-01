import 'package:flutter/foundation.dart';

// provider-graph: ownership-listenable:HostReplyDrafts:reactive-state watch CAT156 -- Mixed workspace text/selected-route mechanics and sending/payload-bound retry identity. Preserve the current operation key and draft lifetime; focused responsibility/caller tests must decide the business-owner split before migration. Not classified as a confirmed business ChangeNotifier violation in this slice.
/// Workspace-owned drafts survive pane rebuilds and keep retries on one operation.
class HostReplyDrafts extends ChangeNotifier {
  final Map<String, _Draft> _drafts = {};
  int _sequence = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _drafts.clear();
    super.dispose();
  }

  String text(String key) => _drafts[key]?.text ?? '';
  bool sending(String key) => _drafts[key]?.sending ?? false;

  /// Why the last reply did not go out, until the next one is tried.
  Object? failure(String key) => _drafts[key]?.failure;
  void setText(String key, String text) {
    if (_disposed) return;
    final draft = _drafts.putIfAbsent(key, _Draft.new);
    if (draft.text == text) return;
    draft.text = text;
    notifyListeners();
  }

  /// The route a reply that is sending, or failed and is unchanged, went to.
  /// It may have arrived, so trying again must not send it another way.
  String? routeInUse(String key) {
    final draft = _drafts[key];
    if (draft == null || draft.operationId == null) return null;
    return draft.sending || draft.text.trim() == draft.operationBody
        ? draft.route
        : null;
  }

  String? begin(String key, String body, {required String route}) {
    if (_disposed) return null;
    final draft = _drafts.putIfAbsent(key, _Draft.new);
    if (draft.sending) return null;
    if (draft.operationBody != body ||
        draft.route != route ||
        draft.operationId == null) {
      draft.operationBody = body;
      draft.route = route;
      draft.operationId =
          'reply-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    }
    draft.sending = true;
    draft.failure = null;
    notifyListeners();
    return draft.operationId;
  }

  /// Ends the send; after a [failure] the words come back to be tried again.
  void finish(String key, String operation, {Object? failure}) {
    if (_disposed) return;
    final draft = _drafts[key];
    if (draft == null || draft.operationId != operation) return;
    draft.sending = false;
    draft.failure = failure;
    if (failure != null) {
      // What was typed meanwhile follows it.
      final body = draft.operationBody ?? '';
      if (!draft.text.startsWith(body)) {
        draft.text = [
          body,
          ?draft.text.trim().isEmpty ? null : draft.text,
        ].join('\n');
      }
    } else {
      if (draft.text.trim() == draft.operationBody) draft.text = '';
      draft.operationId = null;
      draft.operationBody = null;
    }
    notifyListeners();
  }

  void clear() {
    if (_disposed) return;
    _drafts.clear();
    notifyListeners();
  }
}

class _Draft {
  String text = '';
  String? operationId;
  String? operationBody;
  String? route;
  bool sending = false;
  Object? failure;
}
