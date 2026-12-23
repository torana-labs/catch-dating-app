import {defineArea, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {"sales-messages": true}
  interface AdminRouteFields {salesMessagesView: "approve" | "send"}
}

export default defineArea({
  id: "sales-messages",
  path: "/sales/messages",
  title: "Messages",
  icon: "partner",
  frame: "redrawn",
  roles: ["admin", "adminOwner"],
  navigation: {},
  routeDefaults: {salesMessagesView: "approve"},
  routes: [
    route("/sales/messages/*", "sales-messages"),
    route("/sales/messages/send", "sales-messages", {title: "Messages to send", salesMessagesView: "send"}),
    route("/sales/messages/:salesDraftId", "sales-messages", {title: "Message"}),
  ],
});
