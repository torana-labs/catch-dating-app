import {defineArea, owner, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {stoppedDrafts: true}
}

export default defineArea({
  id: "stoppedDrafts",
  path: "/stopped-drafts",
  title: "Stopped drafts",
  icon: "organizer",
  roles: owner,
  navigation: {
    owner: {order: 57, section: "Work"},
  },
  routes: [
    route("/stopped-drafts/*", "stoppedDrafts"),
  ],
});
