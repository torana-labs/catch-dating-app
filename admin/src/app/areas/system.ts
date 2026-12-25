import {defineArea, opsAndOwner, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {system: true}
  interface AdminRouteFields {
    systemPage: "features" | null;
  }
}

export default defineArea({
  id: "system",
  path: "/system",
  title: "System",
  icon: "data",
  roles: opsAndOwner,
  navigation: {
    owner: {order: 130, section: "Setup"},
    ops: {order: 90, section: "Setup"},
  },
  routeDefaults: {systemPage: null},
  routes: [
    route("/system/*", "system"),
    route("/system/features", "system", {systemPage: "features", title: "What is on"}),
    // Agent activity and Data quality moved into System; old links keep working.
    route("/operations/*", "system", {redirect: "/system"}),
    route("/quality/*", "system", {redirect: "/system"}),
  ],
});
