import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Chats with nobody in it yet, and [actions] to change that.
CatchEmptyState chatsEmptyState(
  AppLocalizations l10n, {
  List<Widget> actions = const [],
}) => CatchEmptyState(
  icon: CatchIcons.chat,
  title: l10n.chatsEmptyStateNoCatchesTitle,
  message: l10n.chatsEmptyStateNoCatchesMessage,
  actions: actions,
);

/// A search in Chats that found nobody.
CatchEmptyState chatsNoSearchResultsState(AppLocalizations l10n) =>
    CatchEmptyState(
      icon: CatchIcons.chat,
      title: l10n.chatsEmptyStateNoSearchResultsTitle,
      message: l10n.chatsEmptyStateNoSearchResultsMessage,
    );
