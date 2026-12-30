import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What Chats says when there are no conversations yet, or none match the
/// search.
class ChatsEmptyState extends StatelessWidget {
  /// Nobody to talk to yet: chats start at events, so it offers those.
  const ChatsEmptyState({super.key, required VoidCallback onSeeEvents})
    : _search = null,
      _onPressed = onSeeEvents;

  /// Nobody called [search].
  const ChatsEmptyState.noSearchResults({
    super.key,
    required String this._search,
    required VoidCallback onClearSearch,
  }) : _onPressed = onClearSearch;

  final String? _search;
  final VoidCallback _onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchEmptyState.because(switch (_search) {
      null => CatchEmptyReason.firstUse(
        title: l10n.emptyChatsPeopleTitle,
        message: l10n.emptyChatsPeopleBody,
        action: CatchEmptyAction(
          key: const ValueKey<String>('chats-see-events'),
          label: l10n.emptyChatsPeopleAction,
          onPressed: _onPressed,
        ),
      ),
      final search => CatchEmptyReason.noMatch(
        title: l10n.emptyChatsSearchWithNoMatchTitle(search: search),
        clear: CatchEmptyAction(
          key: const ValueKey<String>('chats-clear-search'),
          label: l10n.emptyChatsSearchWithNoMatchAction,
          onPressed: _onPressed,
        ),
      ),
    }, icon: _search == null ? CatchIcons.chat : CatchIcons.search);
  }
}
