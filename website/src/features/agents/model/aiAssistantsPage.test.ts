import fs from "node:fs";
import path from "node:path";
import {describe, expect, it} from "vitest";
import {agentConnectCopy, connectedAgentsCopy} from "@content/agents";
import {applyBrand} from "@content/brand";
import aiAssistants from "@content/playbook/pages/product/ai-assistants.json";

/**
 * /product/ai-assistants/ promises what a connected agent can do. Each
 * promise is held here to the command catalog the agent door serves, so a
 * tool that is withdrawn, or starts publishing by itself, fails this test
 * until the page is changed.
 */
interface CatalogCommand {commandId: string; effect: string; surfaces: string[]; approvedBy?: string}
const catalog = JSON.parse(fs.readFileSync(path.resolve(__dirname, "../../../../../contracts/commands/catalog.json"), "utf8")) as {
  commands: CatalogCommand[];
  reads: {readId: string; surfaces?: string[]}[];
  scopes: Record<string, {title: string; sensitive: boolean}>;
};
const command = (id: string) => catalog.commands.find((item) => item.commandId === id);
const read = (id: string) => catalog.reads.find((item) => item.readId === id);
const page = applyBrand(aiAssistants);
const section = (id: string) => page.sections.find((item) => item.id === id) as {items?: {title: string}[]; steps?: {body: string}[]; ticks?: string[]};

/** Each tile under "What it can do", with the reads or commands an agent runs for it. */
const promises: Record<string, {reads?: string[]; commands?: string[]}> = {
  "List your events": {reads: ["events.list", "events.get"]},
  "Plan a night": {commands: ["event.plan"]},
  "Make promotion links": {commands: ["promotion.create-kit"]},
  "Export form answers": {reads: ["forms.list", "forms.export"]},
  "See who came": {reads: ["attendance.get"]},
  "Write to your guests": {commands: ["message.event-update"]},
};

describe("the AI assistants page", () => {
  it("promises only what a connected agent has a tool for", () => {
    expect(section("what-it-can-do").items?.map((item) => item.title)).toEqual(Object.keys(promises));
    for (const [title, {reads = [], commands = []}] of Object.entries(promises)) {
      for (const id of reads) expect(read(id), `${title}: ${id}`).toBeTruthy();
      for (const id of commands) expect(command(id)?.surfaces, `${title}: ${id}`).toContain("agent");
    }
  });

  it("names every kind of change that waits for the person, and nothing an agent can do alone reaches the public", () => {
    expect(section("approval").items).toHaveLength(3);
    expect(command("event.plan")?.approvedBy).toBe("event.approve-plan");
    expect(command("event.approve-plan")?.surfaces).not.toContain("agent");
    // Everything an agent can run that is more than a private draft is on the page's approval list.
    const beyondDrafts = catalog.commands.filter((item) => item.surfaces.includes("agent") && item.effect !== "draft");
    expect(beyondDrafts.map((item) => item.commandId).sort()).toEqual(["groups.sort-answers", "message.event-update"]);
    expect(catalog.commands.filter((item) => item.surfaces.includes("agent") && ["publishes", "moves-money"].includes(item.effect))).toEqual([]);
  });

  it("says which access starts switched off", () => {
    for (const scope of ["people.contacts:read", "forms:read", "money:read"]) expect(catalog.scopes[scope]?.sensitive, scope).toBe(true);
  });

  it("gives the connector address and the button the connect pages use", () => {
    const steps = section("connect").steps ?? [];
    expect(steps[0].body).toContain(connectedAgentsCopy.empty.address);
    expect(steps[2].body).toContain(`choose ${agentConnectCopy.allow}`);
  });
});
