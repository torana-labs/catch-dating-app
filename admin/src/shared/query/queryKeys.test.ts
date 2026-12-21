import {describe, expect, it} from "vitest";
import {adminQueryKeys} from "./queryKeys";

describe("adminQueryKeys", () => {
  it("keeps finance and mutation domains under the shared admin root", () => {
    expect(adminQueryKeys.finance.paymentRouting()).toEqual([
      "admin",
      "finance",
      "payment-routing",
      "all",
    ]);
    expect(adminQueryKeys.finance.paymentRouting("NP")).toEqual([
      "admin",
      "finance",
      "payment-routing",
      "NP",
    ]);
    expect(adminQueryKeys.organizerIntake.policyDecision()).toEqual([
      "admin",
      "organizer-intake",
      "policy-decision",
    ]);
  });

  it("includes every input that changes an analytics result", () => {
    expect(adminQueryKeys.overview.analytics("30d:week", "live", "owner")).toEqual([
      "admin",
      "overview",
      "analytics",
      "live",
      "owner",
      "30d:week",
    ]);
  });

  it("keeps the agent activity feed under the shared admin root", () => {
    expect(adminQueryKeys.operations.executions()).toEqual([
      "admin",
      "operations",
      "executions",
    ]);
  });

  it("keys a host's partner access by the host it describes", () => {
    expect(adminQueryKeys.sales.partnerAccess("host-one")).toEqual([
      "admin",
      "sales",
      "partner-access",
      "host-one",
    ]);
  });
});
