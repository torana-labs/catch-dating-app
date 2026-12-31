import {reconcileSaleView, salePurposes} from "./saleViewStore";
import {defineProjections} from "../../../platform/dispatch/runtime";

/**
 * A website ticket, offer or form fee payment: its Host Sales view.
 * Served by dispatchGuestPayments (issue #2451); it re-reads its sources,
 * so a retry or a replay converges.
 */
export const hostSaleViewProjections = defineProjections(
  "guestPayments", [{
    id: "hostSaleView", kind: "projection",
    when: ({before, after}) => salePurposes.has(before?.purpose) ||
      salePurposes.has(after?.purpose),
    run: (change, ctx) => reconcileSaleView(ctx.db, change.documentId),
  }]);
