import {defineArea, owner, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {testRecords: true}
}

export default defineArea({
  id: "testRecords",
  path: "/test-records",
  title: "Test records",
  icon: "settings",
  roles: owner,
  navigation: {
    owner: {order: 125, section: "Setup"},
  },
  routes: [
    route("/test-records/*", "testRecords"),
  ],
});
