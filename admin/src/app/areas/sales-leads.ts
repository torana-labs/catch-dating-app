import {defineArea, route} from "../adminAreaKit";

declare module "../adminAreaKit" {
  interface AdminNavIds {"sales-leads": true}
}

export default defineArea({
  id: "sales-leads",
  path: "/sales/leads",
  title: "Website leads",
  icon: "review",
  roles: ["admin", "adminOwner", "salesStaff"],
  navigation: {
    sales: {order: 15, section: "Sales"},
  },
  routes: [
    route("/sales/leads/*", "sales-leads"),
    route("/sales/leads/:salesLeadId", "sales-leads", {title: "Website lead"}),
  ],
});
