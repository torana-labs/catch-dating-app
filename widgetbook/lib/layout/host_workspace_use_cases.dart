import 'package:catch_host_app/forms/offer_settings_screen.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

import '../hosts/operations/shell_fixture.dart';
import '../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Parent selection and preview',
  type: HostNavigationWorkspace,
  path: '[Host]/Layout',
)
Widget hostNavigationWorkspace(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.largeDesktopWindowWidth,
        WidgetbookPreviewLayout.desktopWindowHeight,
      ),
      child: HostNavigationWorkspace(
        spec: HostEditorWorkspace(
          editor: const CatchWorkspacePaneScaffold(
            title: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: 'Organizer',
            ),
            body: CatchEmptyState(title: 'Organizer editor'),
          ),
          preview: const CatchWorkspacePaneScaffold(
            title: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: 'Preview',
            ),
            body: CatchEmptyState(title: 'Public organizer preview'),
          ),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Aligned pane chrome',
  type: CatchWorkspacePaneScaffold,
  path: '[Core patterns]/Viewport',
)
Widget workspacePaneScaffold(BuildContext context) =>
    // Laid out as an expanded Host window, then scaled to the canvas, so the
    // sidebar sits beside the 56 px pane bars it ships with.
    WidgetbookViewportFrame.scaledDevice(
      size: const Size(
        WidgetbookPreviewLayout.desktopChromeWidth,
        WidgetbookPreviewLayout.desktopWindowHeight,
      ),
      child: CatchWorkspaceHeaderLayout(
        child: Row(
          children: [
            CatchTabBar<int>(
              layout: CatchTabBarPlacement.sidebar,
              active: 0,
              items: const [],
              onChanged: (_) {},
              header: const CatchTabBarIdentity(name: 'Catch Host'),
            ),
            Expanded(
              child: CatchNavigationViewport(
                onBack: () {},
                panes: [
                  CatchWorkspacePane(
                    id: 'events',
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tabHome,
                        title: 'Events',
                        button: CatchTopBarButton(
                          label: 'Create event',
                          icon: CatchIcons.add,
                          onPressed: () {},
                        ),
                      ),
                      body: const CatchEmptyState(title: 'Events directory'),
                    ),
                  ),
                  const CatchWorkspacePane(
                    id: 'program',
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tool,
                        title: 'Program',
                        back: CatchTopBarBack(),
                      ),
                      body: CatchEmptyState(title: 'Program detail'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Content-driven header alignment',
  type: CatchWorkspaceHeaderLayout,
  path: '[Core patterns]/Viewport',
)
Widget workspaceHeaderGroup(BuildContext context) =>
    workspacePaneScaffold(context);

@widgetbook.UseCase(
  name: 'Local pane presentation',
  type: CatchWorkspacePaneScope,
  path: '[Core patterns]/Viewport',
)
Widget workspacePaneScope(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.phoneChromeWidth,
        WidgetbookPreviewLayout.compactWorkspaceHeight,
      ),
      child: CatchWorkspacePaneScope(
        isSinglePane: true,
        child: Builder(
          builder: (context) => CatchEmptyState(
            title: CatchWorkspacePaneScope.isSinglePaneOf(context) == true
                ? 'Single pane'
                : 'Concurrent panes',
          ),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Route-owned parent back',
  type: CatchWorkspaceBackScope,
  path: '[Core patterns]/Viewport',
)
Widget workspaceBackScope(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.phoneChromeWidth,
        WidgetbookPreviewLayout.compactWorkspaceHeight,
      ),
      child: CatchWorkspaceBackScope(
        onBack: () {},
        child: const CatchWorkspacePaneScaffold(
          title: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Nested detail',
            back: CatchTopBarBack(),
          ),
          body: CatchEmptyState(title: 'Back returns to the parent selection'),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Router path attachment',
  type: HostWorkspaceRouteScope,
  path: '[Host]/Layout',
)
Widget hostWorkspaceRouteScope(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.expandedWindowWidth,
        WidgetbookPreviewLayout.desktopWindowHeight,
      ),
      child: HostWorkspaceRouteScope(
        onBack: () {},
        panes: const [
          CatchWorkspacePane(
            id: 'selected',
            child: CatchWorkspacePaneScaffold(
              title: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Selected program',
                back: CatchTopBarBack(),
              ),
              body: CatchEmptyState(title: 'Program content'),
            ),
          ),
        ],
        child: const HostNavigationWorkspace(
          spec: HostTaskWorkspace(
            content: CatchWorkspacePaneScaffold(
              title: CatchTopBar(
                variant: CatchTopBarVariant.tabHome,
                title: 'Events',
              ),
              body: CatchEmptyState(title: 'Existing index'),
            ),
          ),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Natural pane header',
  type: CatchWorkspaceHeader,
  path: '[Core patterns]/Viewport',
)
Widget workspaceHeader(BuildContext context) => workspacePaneScaffold(context);

@widgetbook.UseCase(
  name: 'Shared Today route index',
  type: HostWorkspaceIndexScreen,
  path: '[Host]/Layout',
)
Widget hostWorkspaceIndexScreen(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.desktopWindowWidth,
        WidgetbookPreviewLayout.desktopWindowHeight,
      ),
      child: WidgetbookHostShellScope(
        child: HostWorkspaceIndexScreen(
          root: Routes.hostTodayScreen,
          uri: Uri(path: Routes.hostTodayScreen.path),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Retained record and lifted preview',
  type: HostWorkspaceRouteLayout,
  path: '[Host]/Layout',
)
Widget hostWorkspaceRouteFrame(BuildContext context) =>
    WidgetbookViewportFrame.device(
      size: const Size(
        WidgetbookPreviewLayout.wideDesktopWindowWidth,
        WidgetbookPreviewLayout.desktopWindowHeight,
      ),
      child: HostWorkspaceRouteLayout(
        index: const HostNavigationWorkspace(
          spec: HostTaskWorkspace(
            content: CatchWorkspacePaneScaffold(
              title: CatchTopBar(
                variant: CatchTopBarVariant.tabHome,
                title: 'Events',
              ),
              body: CatchEmptyState(title: 'Events directory'),
            ),
          ),
        ),
        navigator: HostWorkspaceRouteBody(
          id: 'editor',
          builder: (context) => const HostNavigationWorkspace(
            spec: HostEditorWorkspace(
              editor: CatchWorkspacePaneScaffold(
                title: CatchTopBar(
                  variant: CatchTopBarVariant.tool,
                  title: 'Event editor',
                  back: CatchTopBarBack(),
                ),
                body: CatchEmptyState(title: 'Draft event'),
              ),
              preview: CatchWorkspacePaneScaffold(
                title: CatchTopBar(
                  variant: CatchTopBarVariant.tool,
                  title: 'Preview',
                  back: CatchTopBarBack(),
                ),
                body: CatchEmptyState(title: 'Public event preview'),
              ),
            ),
          ),
        ),
        ancestors: const [],
        selectedRoute: 'editor',
        onBack: () {},
      ),
    );

@widgetbook.UseCase(
  name: 'Selected record content',
  type: HostWorkspaceRouteBody,
  path: '[Host]/Layout',
)
Widget hostWorkspaceRouteContent(BuildContext context) =>
    hostWorkspaceRouteFrame(context);

@widgetbook.UseCase(
  name: 'Record keys and preview attachments',
  type: HostWorkspaceContentScope,
  path: '[Host]/Layout',
)
Widget hostWorkspaceContentScope(BuildContext context) =>
    hostWorkspaceRouteFrame(context);

@widgetbook.UseCase(
  name: 'Routed record identity',
  type: HostWorkspaceRecordScope,
  path: '[Host]/Layout',
)
Widget hostWorkspaceRecordScope(BuildContext context) =>
    hostWorkspaceRouteFrame(context);

@widgetbook.UseCase(
  name: 'Editor contributes outer preview',
  type: HostWorkspaceEditorLayout,
  path: '[Host]/Layout',
)
Widget hostWorkspaceEditorPane(BuildContext context) =>
    hostWorkspaceRouteFrame(context);

@widgetbook.UseCase(
  name: 'Signed-out preferences boundary',
  type: HostOfferSettingsScreen,
  path: '[Host]/Layout',
)
Widget hostOfferPreferencesRoute(BuildContext context) =>
    WidgetbookHostShellScope(
      uid: null,
      child: HostOfferSettingsScreen(
        organizerId: 'organizer',
        eventId: 'event',
        onBack: () {},
      ),
    );
