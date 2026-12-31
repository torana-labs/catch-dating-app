import {defineArea, owner, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {askOutmore: true}
}

export default defineArea({
  id: "askOutmore",
  path: "/ask-outmore",
  title: "Website questions",
  icon: "chat",
  roles: owner,
  navigation: {
    owner: {order: 120, section: "Insights"},
  },
  routes: [
    route("/ask-outmore/*", "askOutmore"),
  ],
});
