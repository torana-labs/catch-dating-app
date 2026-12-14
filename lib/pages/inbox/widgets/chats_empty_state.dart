import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class ChatsEmptyState extends StatelessWidget {
  const ChatsEmptyState({super.key, this.title, this.message})
    : _variant = _ChatsEmptyStateVariant.noCatches;

  const ChatsEmptyState.noSearchResults({super.key})
    : title = null,
      message = null,
      _variant = _ChatsEmptyStateVariant.noSearchResults;

  final String? title;
  final String? message;
  final _ChatsEmptyStateVariant _variant;

  @override
  Widget build(BuildContext context) {
    final resolvedTitle = title ?? _variant.title(context.l10n);
    final resolvedMessage = message ?? _variant.message(context.l10n);
    return CatchEmptyState(
      icon: CatchIcons.like,
      title: resolvedTitle,
      message: resolvedMessage,
      padding: CatchInsets.contentRelaxed,
      titleStyle: CatchTextStyles.displayXs(context),
    );
  }
}

enum _ChatsEmptyStateVariant {
  noCatches,
  noSearchResults;

  String title(AppLocalizations l10n) => switch (this) {
    _ChatsEmptyStateVariant.noCatches => l10n.chatsEmptyStateNoCatchesTitle,
    _ChatsEmptyStateVariant.noSearchResults =>
      l10n.chatsEmptyStateNoSearchResultsTitle,
  };

  String message(AppLocalizations l10n) => switch (this) {
    _ChatsEmptyStateVariant.noCatches => l10n.chatsEmptyStateNoCatchesMessage,
    _ChatsEmptyStateVariant.noSearchResults =>
      l10n.chatsEmptyStateNoSearchResultsMessage,
  };
}
