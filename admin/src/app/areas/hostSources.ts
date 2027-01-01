import {defineArea, owner, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {hostSources: true}
}

export default defineArea({
  id: "hostSources",
  path: "/host-sources",
  title: "Where hosts come from",
  icon: "insights",
  roles: owner,
  navigation: {
    owner: {order: 102, section: "Insights"},
  },
  routes: [
    route("/host-sources/*", "hostSources"),
  ],
});
