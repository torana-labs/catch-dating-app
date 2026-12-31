import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Closed presentation contracts. Feature content cannot choose column counts.
sealed class HostWorkspaceSpec {
  const HostWorkspaceSpec();
  List<CatchWorkspacePane> _panes();
  String get _compactPaneId;
  VoidCallback? get _onBack;
}

final class HostDirectoryWorkspace<T extends Object> extends HostWorkspaceSpec {
  const HostDirectoryWorkspace({
    required this.index,
    required this.selection,
    required this.detailBuilder,
    required this.unselected,
    this.onBack,
    this.recordId,
  });
  final Widget index;
  final T? selection;
  final Widget Function(T) detailBuilder;
  final Widget unselected;
  final VoidCallback? onBack;
  final String Function(T)? recordId;

  @override
  List<CatchWorkspacePane> _panes() => [
    CatchWorkspacePane(id: 'index', child: index),
    CatchWorkspacePane(
      id: selection == null
          ? 'placeholder'
          : (recordId?.call(selection!) ?? 'record'),
      child: selection == null ? unselected : detailBuilder(selection!),
    ),
  ];
  @override
  String get _compactPaneId =>
      selection == null ? 'index' : (recordId?.call(selection!) ?? 'record');
  @override
  VoidCallback? get _onBack => selection == null ? null : onBack;
}

/// A form with a live preview of the page it edits beside it.
final class HostEditorWorkspace extends HostWorkspaceSpec {
  const HostEditorWorkspace({
    required this.editor,
    required this.preview,
    this.showPreview = true,
  });
  final Widget editor;
  final Widget preview;
  final bool showPreview;
  @override
  List<CatchWorkspacePane> _panes() => [
    CatchWorkspacePane(
      id: 'index',
      mode: CatchWorkspacePaneMode.editor,
      child: editor,
    ),
    if (showPreview) CatchWorkspacePane(id: 'placeholder', child: preview),
  ];
  @override
  String get _compactPaneId => 'index';
  @override
  VoidCallback? get _onBack => null;
}

final class HostTaskWorkspace extends HostWorkspaceSpec {
  const HostTaskWorkspace({required this.content});
  final Widget content;
  @override
  List<CatchWorkspacePane> _panes() => [
    CatchWorkspacePane(id: 'index', child: content),
  ];
  @override
  String get _compactPaneId => 'index';
  @override
  VoidCallback? get _onBack => null;
}

/// Sole adapter from semantic workspaces and router ancestry to physical panes.
class HostNavigationWorkspace extends StatelessWidget {
  const HostNavigationWorkspace({super.key, required this.spec});
  final HostWorkspaceSpec spec;

  @override
  Widget build(BuildContext context) {
    final route = context
        .dependOnInheritedWidgetOfExactType<HostWorkspaceRouteScope>();
    final record = context
        .dependOnInheritedWidgetOfExactType<HostWorkspaceRecordScope>();
    final content = context
        .dependOnInheritedWidgetOfExactType<HostWorkspaceContentScope>();
    if (spec case final HostEditorWorkspace editor
        when record != null && content != null) {
      return CatchNavigationViewport(
        contributionOnly: true,
        panes: [
          CatchWorkspacePane(
            id: record.id,
            child: HostWorkspaceEditorLayout(
              id: record.id,
              spec: editor,
              attachments: content.attachments,
              onChanged: content.onAttachmentsChanged,
            ),
          ),
        ],
      );
    }
    final ownPanes = spec._panes();
    final routePanes = route?.panes ?? const <CatchWorkspacePane>[];
    final base = routePanes.isEmpty
        ? ownPanes
        : ownPanes
              .where(
                (pane) =>
                    pane.id != 'placeholder' &&
                    !routePanes.any((routePane) => routePane.id == pane.id),
              )
              .toList();
    return CatchNavigationViewport(
      resizeLabel: context.l10n.hostWorkspaceResizeColumn,
      onBack: routePanes.isEmpty ? spec._onBack : route!.onBack,
      compactPaneId: routePanes.isEmpty
          ? spec._compactPaneId
          : route!.compactPaneId ?? routePanes.last.id,
      panes: [...base, ...routePanes],
    );
  }
}

/// Router-owned attachment of selected content to the existing pane path.
class HostWorkspaceRouteScope extends InheritedWidget {
  const HostWorkspaceRouteScope({
    super.key,
    required this.panes,
    required this.onBack,
    required super.child,
    this.navigatorRoot = false,
    this.compactPaneId,
  });

  final String? compactPaneId;
  final bool navigatorRoot;
  static bool isNavigatorRoot(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<HostWorkspaceRouteScope>()
          ?.navigatorRoot ??
      false;

  final List<CatchWorkspacePane> panes;
  final VoidCallback onBack;
  @override
  bool updateShouldNotify(HostWorkspaceRouteScope oldWidget) => true;
}

/// The pages open in one workspace, and the key each one's content keeps.
///
/// A page and the pane that shows the same record beside the list share the
/// record's first key, so turning the device moves one element instead of
/// building a second. A record opened twice gets a key of its own for the
/// second page.
class HostWorkspaceRecords {
  final _keys = <String, List<GlobalKey>>{};
  final _open = <String, int>{};

  /// The key a pane shows [id] with.
  GlobalKey keyOf(String id) =>
      (_keys[id] ??= [GlobalKey(debugLabel: id)]).first;

  bool hasPage(String id) => _open.containsKey(id);

  /// The key a newly opened page of [id] keeps until it [release]s it.
  GlobalKey claim(String id) {
    final open = _open[id] = (_open[id] ?? 0) + 1;
    if (open == 1) return keyOf(id);
    final key = GlobalKey(debugLabel: '$id ($open)');
    _keys[id]!.add(key);
    return key;
  }

  void release(String id, GlobalKey key) {
    final open = _open[id]! - 1;
    if (open == 0) {
      _open.remove(id);
    } else {
      _open[id] = open;
      _keys[id]!.remove(key);
    }
  }
}

/// One route's content, shown once: by its own page on a phone, by its pane on
/// a wide screen.
///
/// On a phone every page keeps its content while others lie over it, so a page
/// slides over the one it was opened from and back off it. On a wide screen
/// the selected page fills its pane, and the pages under it hand their content
/// to the ancestor panes in the same frame.
///
/// It also gives the content its Back ([CatchWorkspaceBackScope]): what every
/// back arrow, close and finished task inside uses.
class HostWorkspaceRouteBody extends StatefulWidget {
  const HostWorkspaceRouteBody({
    super.key,
    required this.id,
    required this.builder,
  }) : isIndex = false,
       onBack = null;

  /// The list a workspace opens on. Beside its record it is the first pane;
  /// on a phone it is the page underneath.
  const HostWorkspaceRouteBody.index({
    super.key,
    required this.id,
    required VoidCallback this.onBack,
    required this.builder,
  }) : isIndex = true;

  final String id;
  final WidgetBuilder builder;
  final bool isIndex;

  /// Null for a record, which goes back the way its workspace does.
  final VoidCallback? onBack;

  @override
  State<HostWorkspaceRouteBody> createState() => _HostWorkspaceRouteBodyState();
}

class _HostWorkspaceRouteBodyState extends State<HostWorkspaceRouteBody> {
  HostWorkspaceRecords? _records;
  GlobalKey? _pageKey;

  @override
  void didUpdateWidget(HostWorkspaceRouteBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _release(oldWidget.id);
  }

  @override
  void dispose() {
    _release(widget.id);
    super.dispose();
  }

  void _release(String id) {
    if (_pageKey case final key?) _records!.release(id, key);
    _pageKey = null;
  }

  @override
  Widget build(BuildContext context) {
    final content = context
        .dependOnInheritedWidgetOfExactType<HostWorkspaceContentScope>();
    final route = context
        .dependOnInheritedWidgetOfExactType<HostWorkspaceRouteScope>();
    final page = route?.navigatorRoot ?? false;
    if (content == null) {
      return widget.isIndex && page
          ? const SizedBox.shrink()
          : widget.builder(context);
    }
    final records = _records = content.records;
    if (page) _pageKey ??= records.claim(widget.id);
    final shown = content.compact
        // Kept for when the screen is wide again, unless a page has it.
        ? page || !records.hasPage(widget.id)
        : !page ||
              !widget.isIndex &&
                  content.activeId == widget.id &&
                  _isTopPage(context);
    if (!shown) return const SizedBox.shrink();
    final leave = widget.onBack ?? (page ? route!.onBack : null);
    final Widget child = KeyedSubtree(
      key: content.compact && page ? _pageKey : records.keyOf(widget.id),
      child: widget.isIndex
          ? Builder(builder: widget.builder)
          : HostWorkspaceRecordScope(
              id: widget.id,
              child: Builder(builder: widget.builder),
            ),
    );
    return leave == null
        ? child
        : CatchWorkspaceBackScope(
            onBack: page ? () => _askToLeave(leave) : leave,
            onDone: leave,
            child: child,
          );
  }

  /// A page that asks before it closes, or that can't close yet, is heard
  /// first, as it is for a swipe or the system's back.
  void _askToLeave(VoidCallback leave) {
    final route = ModalRoute.of(context);
    if (route?.popDisposition == RoutePopDisposition.doNotPop) {
      route!.onPopInvokedWithResult(false, null);
    } else {
      leave();
    }
  }

  /// Whether no other page of the router lies over this one. A screen a page
  /// opens itself (a map picker, a preview) is not a page: this one stays
  /// built under it, or everything typed here would be gone on return.
  static bool _isTopPage(BuildContext context) {
    // Both are listened to, so a page pushed or popped rebuilds this one.
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final page = ModalRoute.settingsOf(context);
    return current || page == Navigator.of(context).widget.pages.lastOrNull;
  }
}

/// The router's frame around one workspace.
///
/// On a phone it is the router's own stack of pages: the list, and each page
/// over it. On a wide screen it is a strip of panes, with the selected page
/// beside its list and ancestors. Either way each record is one element
/// ([HostWorkspaceRecords]), whichever side holds it.
class HostWorkspaceRouteLayout extends StatefulWidget {
  const HostWorkspaceRouteLayout({
    super.key,
    required this.index,
    required this.navigator,
    required this.ancestors,
    required this.selectedRoute,
    String? selectedContentId,
    required this.onBack,
    this.hasPageBeneath = true,
  }) : selectedContentId = selectedContentId ?? selectedRoute;
  final Widget index;
  final Widget navigator;
  final List<CatchWorkspacePane> ancestors;
  final String? selectedRoute;
  final String? selectedContentId;
  final VoidCallback onBack;

  /// False when a link opened the selected page with nothing under it: the
  /// system's back then goes to its parent, as the page's own does.
  final bool hasPageBeneath;

  @override
  State<HostWorkspaceRouteLayout> createState() =>
      _HostWorkspaceRouteLayoutState();
}

class _HostWorkspaceRouteLayoutState extends State<HostWorkspaceRouteLayout> {
  final _records = HostWorkspaceRecords();
  final _navigatorKey = GlobalKey(debugLabel: 'host workspace pages');
  final _attachments = <String, ValueNotifier<Widget?>>{};

  /// The panes in view when the screen was last wide, the list first.
  Set<String> _panes = const {};
  static const _indexPane = 'index';

  void _attachmentsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final preview in _attachments.values) {
      preview.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatchViewport.atWidth(
    breakpoint: CatchComponentLayout.navigationViewportSplitMinWidth,
    compactBuilder: (_) => _frame(
      compact: true,
      child: _HostWorkspaceStack(
        layout: widget,
        pages: _pages,
        kept: [
          // A page is over the list, so the list is not itself in view.
          if (widget.selectedRoute != null) ...[
            if (_panes.contains(_indexPane)) widget.index,
            for (final ancestor in widget.ancestors)
              if (_panes.contains(ancestor.id)) ancestor.child,
          ],
        ],
      ),
    ),
    expandedBuilder: (_) {
      _panes = {
        _indexPane,
        for (final ancestor in widget.ancestors) ancestor.id,
      };
      return _frame(
        compact: false,
        child: _HostWorkspaceStrip(
          layout: widget,
          pages: _pages,
          preview: _attachments[widget.selectedContentId],
        ),
      );
    },
  );

  HostWorkspaceContentScope _frame({
    required bool compact,
    required Widget child,
  }) => HostWorkspaceContentScope(
    records: _records,
    compact: compact,
    activeId: widget.selectedContentId,
    attachments: _attachments,
    onAttachmentsChanged: _attachmentsChanged,
    child: child,
  );

  /// The router's own Navigator, one element at every width.
  KeyedSubtree get _pages => KeyedSubtree(
    key: _navigatorKey,
    child: HostWorkspaceRouteScope(
      panes: const [],
      onBack: widget.onBack,
      navigatorRoot: true,
      child: widget.navigator,
    ),
  );
}

/// A phone's frame: the router's pages, over one another.
class _HostWorkspaceStack extends StatelessWidget {
  const _HostWorkspaceStack({
    required this.layout,
    required this.pages,
    required this.kept,
  });
  final HostWorkspaceRouteLayout layout;
  final Widget pages;

  /// The list and the ancestors a wide screen showed. One without a page of
  /// its own, because a link opened the record alone, keeps its scroll and
  /// drafts here until the screen is wide again.
  final List<Widget> kept;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (kept.isNotEmpty)
        Offstage(
          child: TickerMode(
            enabled: false,
            child: ExcludeFocus(child: Stack(children: kept)),
          ),
        ),
      PopScope(
        canPop: layout.selectedRoute == null || layout.hasPageBeneath,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) layout.onBack();
        },
        child: pages,
      ),
    ],
  );
}

/// A wide screen's frame: the list, the ancestors, the selected page and its
/// preview, side by side.
class _HostWorkspaceStrip extends StatelessWidget {
  const _HostWorkspaceStrip({
    required this.layout,
    required this.pages,
    required this.preview,
  });
  final HostWorkspaceRouteLayout layout;
  final Widget pages;
  final ValueNotifier<Widget?>? preview;

  @override
  Widget build(BuildContext context) => HostWorkspaceRouteScope(
    panes: [
      ...layout.ancestors,
      if (layout.selectedRoute case final selected?)
        CatchWorkspacePane(
          id: selected,
          mode: preview == null
              ? CatchWorkspacePaneMode.directory
              : CatchWorkspacePaneMode.editor,
          child: pages,
        ),
      if (preview case final preview?)
        CatchWorkspacePane(
          id: '${layout.selectedRoute}.preview',
          child: ValueListenableBuilder<Widget?>(
            valueListenable: preview,
            builder: (context, child, _) => child ?? const SizedBox.shrink(),
          ),
        ),
    ],
    compactPaneId: layout.selectedRoute,
    onBack: layout.onBack,
    child: Stack(
      fit: StackFit.expand,
      children: [
        layout.index,
        if (layout.selectedRoute == null) Offstage(child: pages),
      ],
    ),
  );
}

/// Publishes route records and editor preview attachments.
class HostWorkspaceContentScope extends InheritedWidget {
  const HostWorkspaceContentScope({
    super.key,
    required this.records,
    required this.compact,
    required this.activeId,
    required this.attachments,
    required this.onAttachmentsChanged,
    required super.child,
  });
  final HostWorkspaceRecords records;

  /// Whether pages lie over one another, as on a phone, rather than beside.
  final bool compact;
  final String? activeId;
  final Map<String, ValueNotifier<Widget?>> attachments;
  final VoidCallback onAttachmentsChanged;

  @override
  bool updateShouldNotify(HostWorkspaceContentScope oldWidget) =>
      activeId != oldWidget.activeId || compact != oldWidget.compact;
}

/// Identifies the record contributing content to the router frame.
class HostWorkspaceRecordScope extends InheritedWidget {
  const HostWorkspaceRecordScope({
    super.key,
    required this.id,
    required super.child,
  });
  final String id;
  @override
  bool updateShouldNotify(HostWorkspaceRecordScope oldWidget) =>
      id != oldWidget.id;
}

/// A routed editor contributes its preview to the enclosing strip. It never
/// starts a second horizontal viewport inside an existing navigation pane.
class HostWorkspaceEditorLayout extends StatefulWidget {
  const HostWorkspaceEditorLayout({
    super.key,
    required this.id,
    required this.spec,
    required this.attachments,
    required this.onChanged,
  });
  final String id;
  final HostEditorWorkspace spec;
  final Map<String, ValueNotifier<Widget?>> attachments;
  final VoidCallback onChanged;
  @override
  State<HostWorkspaceEditorLayout> createState() =>
      _HostWorkspaceEditorLayoutState();
}

class _HostWorkspaceEditorLayoutState extends State<HostWorkspaceEditorLayout> {
  @override
  void initState() {
    super.initState();
    _publish();
  }

  @override
  void didUpdateWidget(HostWorkspaceEditorLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    _publish();
  }

  void _publish() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final preview = widget.spec.showPreview ? widget.spec.preview : null;
      final existing = widget.attachments[widget.id];
      if (existing == null && preview != null) {
        widget.attachments[widget.id] = ValueNotifier(preview);
        widget.onChanged();
      } else if (existing != null) {
        existing.value = preview;
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.spec.editor;
}

Uri hostWorkspaceIndexUri(Uri uri) => uri.replace(
  queryParameters: {
    for (final entry in uri.queryParameters.entries)
      if (!const {'eventId', 'section', 'setting'}.contains(entry.key))
        entry.key: entry.value,
  },
);

/// Whether a record opens beside the list on this screen. On a phone it is a
/// page over the list instead.
bool hostOpensBeside(BuildContext context) {
  final content = context
      .getInheritedWidgetOfExactType<HostWorkspaceContentScope>();
  return content != null && !content.compact;
}

/// The one way a Host page closes: its back arrow, its X and its Cancel. A bar's
/// `CatchTopBarBack` does it by default, so a page only calls this elsewhere.
///
/// It returns to the page this one was opened from; with nothing beneath,
/// because a link opened it, to the page's parent. A page that asks before it
/// closes is heard first. [fallback] is that parent where a page is shown
/// outside the Host's workspaces.
void hostWorkspaceBack(BuildContext context, {String? fallback}) {
  if (CatchWorkspaceBackScope.maybeOf(context) case final scope?) {
    return scope.onBack();
  }
  final router = _routerOf(context);
  if (router == null) {
    unawaited(Navigator.of(context).maybePop());
  } else if (router.canPop()) {
    router.pop();
  } else if (fallback != null) {
    router.go(fallback);
  }
}

/// Closes a page whose task is done, with [result] for whoever opened it. It
/// goes where [hostWorkspaceBack] does, without asking.
void hostWorkspaceDone(BuildContext context, [Object? result]) {
  final router = _routerOf(context);
  final scope = CatchWorkspaceBackScope.maybeOf(context);
  if (router == null) {
    Navigator.of(context).pop(result);
  } else if (router.canPop() && (result != null || scope == null)) {
    router.pop(result);
  } else if (scope != null) {
    (scope.onDone ?? scope.onBack)();
  }
}

/// The router that opened the page [context] is in, or null for a screen a page
/// opened over itself, such as a map picker: its own Navigator closes that one.
GoRouter? _routerOf(BuildContext context) =>
    ModalRoute.settingsOf(context) is Page ? GoRouter.maybeOf(context) : null;

/// Leaves every open page for a place of its own: a tab's home, sign-in, the
/// first screens. Anything else opens over the page it was asked from, with
/// `context.pushNamed`, so it slides in and [hostWorkspaceBack] returns there.
void hostSwitchTo(
  BuildContext context,
  Routes place, {
  Map<String, String> query = const {},
  Object? extra,
}) {
  assert(
    hostPlaces.contains(place),
    '${place.name} is a page: open it with pushNamed, so Back returns.',
  );
  context.go(
    Uri(
      path: place.path,
      queryParameters: query.isEmpty ? null : query,
    ).toString(),
    extra: extra,
  );
}

/// What [hostSwitchTo] goes to. Every other route is a page.
const hostPlaces = {
  Routes.authScreen,
  Routes.startScreen,
  Routes.hostStartScreen,
  Routes.hostWorkScreen,
  Routes.hostTodayScreen,
  Routes.hostEventsScreen,
  Routes.hostAudienceScreen,
  Routes.hostInboxScreen,
  Routes.hostOrganizerScreen,
};
