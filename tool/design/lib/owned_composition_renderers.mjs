// Implementation fragments of one cataloged owner, not extra UI components.
// Match source, library, owner, method and return type. Moving a helper or
// adding a sibling cannot inherit this exception. Resolved Catch UI lints
// independently enforce construction ownership and the closed Field protocol.
const ui = "packages/catch_ui/lib/src/";
const field = `${ui}components/catch_field.dart`;
const declarations = [];
function declare(file, library, owner, names, returns) {
  for (const name of names) for (const returnType of returns) {
    declarations.push({file, library, owner, name, returnType});
  }
}
declare(`${ui}components/catch_field_adapters.dart`, field, null,
  ["_catchFieldChoices", "_catchFieldOptionCards", "_catchFieldStepper", "_catchFieldSelect"], ["CatchField<T>"]);
declare(`${ui}components/catch_field_render.dart`, field, null, ["_renderField"], ["Widget"]);
// Private to a cataloged owner: Banner fixes its body feedback and exposes no
// independently callable component or feature-level rendering API.
declare(`${ui}components/catch_banner.dart`, `${ui}components/catch_banner.dart`,
  "CatchBanner", ["_buildBodyFeedback"], ["Widget"]);
// Route-argument factories: each router turns its route's URI and extra into
// the screen it mounts. They construct one screen (or pick one of a route's
// screens by its view), add no UI of their own, and sit beside the GoRoutes
// that call them; the Phase 4 router split (#2373) moved them out of
// go_router.dart.
declare("apps/host/lib/routing/host_router.dart", "apps/host/lib/routing/host_router.dart", null,
  ["hostFormScreenForUri", "hostAudienceScreenForUri", "hostOrganizerScreenForUri"], ["Widget"]);
declare("apps/host/lib/routing/host_router.dart", "apps/host/lib/routing/host_router.dart", null,
  ["_eventDetailScreen"], ["EventDetailScreen"]);
declare("apps/consumer/lib/routing/detail_route_pages.dart", "apps/consumer/lib/routing/consumer_router.dart", null,
  ["_eventDetailScreen"], ["EventDetailScreen"]);

export function isOwnedCompositionRenderer(entry) {
  return declarations.some((expected) => Object.entries(expected)
    .every(([key, value]) => entry[key] === value));
}
