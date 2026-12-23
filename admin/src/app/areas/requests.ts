import {adminRoleClaimKeys, defineArea, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {requests: true}
}

/** What a person's own assistants ask them to approve. Reached from Needs you and from an assistant's link. */
export default defineArea({
  id: "requests",
  path: "/requests",
  title: "Requests",
  icon: "home",
  frame: "redrawn",
  roles: adminRoleClaimKeys,
  navigation: {},
  routes: [
    route("/requests/*", "requests"),
    route("/requests/:approvalId", "requests", {title: "Request"}),
  ],
});
