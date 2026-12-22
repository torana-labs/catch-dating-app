import assert from "node:assert/strict";
import test from "node:test";
import {csvField, istDate, ledgerCsv} from "./moneyLedgerExport";
import {HOME_CURRENCY} from "../locations/marketConfig";

test("ledger rows render as CSV in rupees, oldest first", () => {
  const csv = ledgerCsv([
    {date: "2026-11-03", type: "Payment received", reference: "2026-27/031",
      party: "Moonmoth", description: "Paid by Razorpay payment link",
      amountMinor: 1_000_000, gstMinor: 0, status: "paid"},
    {date: "2026-11-01", type: "Invoice", reference: "2026-27/031",
      party: "Lantern Lane, Social", description: "Commission for 2026-10",
      amountMinor: 640_050, gstMinor: 0, status: "sent"},
  ]);
  assert.equal(csv, [
    "Date,Type,Reference,Party,Description,Amount (INR),GST (INR),Status",
    "2026-11-01,Invoice,2026-27/031,\"Lantern Lane, Social\"," +
      "Commission for 2026-10,6400.50,0.00,sent",
    "2026-11-03,Payment received,2026-27/031,Moonmoth," +
      "Paid by Razorpay payment link,10000.00,0.00,paid",
  ].join("\n") + "\n");
});

test("CSV fields defuse spreadsheet formulas and quote separators", () => {
  assert.equal(csvField("=HYPERLINK(1)"), "'=HYPERLINK(1)");
  assert.equal(csvField("-12.50"), "-12.50");
  assert.equal(csvField("say \"hi\""), "\"say \"\"hi\"\"\"");
  assert.equal(istDate(Date.UTC(2026, 9, 31, 19)), "2026-11-01");
});

test("ledger amounts are named in the catalog's home currency", () => {
  // Catch's books are in the market catalog's home currency, which is INR;
  // the column names the accountant's import maps stay as they were.
  assert.equal(HOME_CURRENCY, "INR");
  assert.equal(ledgerCsv([]).split("\n")[0],
    `Date,Type,Reference,Party,Description,Amount (${HOME_CURRENCY}),` +
    `GST (${HOME_CURRENCY}),Status`);
});
