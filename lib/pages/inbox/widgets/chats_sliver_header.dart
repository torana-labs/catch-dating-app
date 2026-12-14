import 'package:catch_dating_app/pages/inbox/chats_search_header_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum ConsumerChatScope { events, messages }

double chatsBrowseHeaderHeight({required BuildContext context}) =>
    CatchLegacyTopBar.primaryRail(
      title: context.l10n.consumerChatsTitle,
    ).contentHeightFor(context);

class ChatsBrowseHeader extends StatefulWidget {
  const ChatsBrowseHeader({
    super.key,
    required this.showSearchAction,
    required this.searchValue,
    required this.onSearchChanged,
    this.compactForPrimaryRail = false,
    this.actions = const [],
    this.consumerScope,
    this.onConsumerScopeChanged,
  });

  final bool showSearchAction;
  final String searchValue;
  final ValueChanged<String>? onSearchChanged;
  final bool compactForPrimaryRail;
  final List<Widget> actions;
  final ConsumerChatScope? consumerScope;
  final ValueChanged<ConsumerChatScope>? onConsumerScopeChanged;

  @override
  State<ChatsBrowseHeader> createState() => _ChatsBrowseHeaderState();
}

class _ChatsBrowseHeaderState extends State<ChatsBrowseHeader> {
  late final ChatsSearchHeaderController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = ChatsSearchHeaderController();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = widget.searchValue;
    final searchActive =
        widget.consumerScope != ConsumerChatScope.events &&
        _searchController.isSearchActive(query);

    final search = CatchTopBarSearch(
      copy: catchSearchFieldCopy(context.l10n),
      contract: CatchContractConstraints.mobileFormStateChatsInboxSearchQuery,
      enabled: widget.showSearchAction || searchActive,
      expanded: searchActive,
      onExpandedChanged: (expanded) =>
          setState(() => _searchController.setExpanded(expanded)),
      value: query,
      onChanged: widget.onSearchChanged ?? (_) {},
      placeholder: l10n.sharedSearchByNameHint,
      autofocus: true,
      onSubmitted: _closeEmptySearch,
      onFocusChanged: _handleSearchFocusChanged,
      tooltip: l10n.consumerSearchChatsAction,
      semanticLabel: l10n.consumerSearchChatsAction,
    );
    final topBar = CatchLegacyTopBar.primaryRail(
      title: l10n.consumerChatsTitle,
      search: search,
      actions: widget.actions,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        topBar,
        if (widget.consumerScope != null)
          CatchPageTabBar<ConsumerChatScope>(
            options: [
              CatchOption(
                value: ConsumerChatScope.events,
                label: l10n.eventChatsTab,
              ),
              CatchOption(
                value: ConsumerChatScope.messages,
                label: l10n.directMessagesTab,
              ),
            ],
            selected: widget.consumerScope!,
            onChanged: widget.onConsumerScopeChanged,
          ),
      ],
    );
  }

  void _closeEmptySearch(String value) {
    if (_searchController.closeAfterSubmitted(value)) {
      setState(() {});
    }
  }

  void _handleSearchFocusChanged(bool focused) {
    if (_searchController.closeAfterFocusChanged(
      focused: focused,
      query: widget.searchValue,
    )) {
      setState(() {});
    }
  }
}
