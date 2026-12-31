import {defineArea, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {notifySignups: true}
}

export default defineArea({
  id: "notifySignups",
  path: "/get-notified",
  title: "Get notified",
  icon: "notifications",
  roles: ["admin", "adminOwner"],
  navigation: {
    owner: {order: 116, section: "Insights"},
    ops: {order: 116, section: "Insights"},
  },
  routes: [
    route("/get-notified/*", "notifySignups"),
  ],
});
