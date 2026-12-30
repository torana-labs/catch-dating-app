import {defineArea, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {walkthroughs: true}
}

/** The people the server lets read and change walkthroughs: admins and the owner. */
export default defineArea({
  id: "walkthroughs",
  path: "/walkthroughs",
  title: "Walkthroughs",
  icon: "event",
  roles: ["admin", "adminOwner"],
  navigation: {
    owner: {order: 55, section: "Work"},
    ops: {order: 45, section: "Work"},
  },
  routes: [
    route("/walkthroughs/*", "walkthroughs"),
    route("/walkthroughs/:bookingId", "walkthroughs", {title: "Walkthrough"}),
  ],
});
