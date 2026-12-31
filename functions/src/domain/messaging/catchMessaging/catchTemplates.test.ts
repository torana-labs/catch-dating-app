import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import test from "node:test";
import {CATCH_TEMPLATES, type CatchTemplateName} from "./catchTemplates";

const page = readFileSync(resolve(process.cwd(),
  "../docs/whatsapp_templates.md"), "utf8");
const waiting: CatchTemplateName[] = ["event_booking_confirmed",
  "event_details_changed", "event_cancelled", "event_starts_soon",
  "city_open"];

test("the page people submit from says what we will send", () => {
  for (const name of waiting) {
    const {snapshot, text} = CATCH_TEMPLATES[name];
    const variables = snapshot.variableNames;
    const body = text(Object.fromEntries(variables.map((variable, index) =>
      [variable, `{{${index + 1}}}`])));
    const section = page.split(`### \`${name}\`\n`)[1]?.split("\n### ")[0];
    assert.ok(section, `${name} is missing`);
    assert.ok(section.includes(`\n${body}\n`), `${name} has other words`);
    assert.match(section, new RegExp(`Category: ${snapshot.category}`, "iu"));
    variables.forEach((variable, index) => assert.ok(section.includes(
      `| {{${index + 1}}} | \`${variable}\` |`), `${name} ${variable}`));
    // Meta refuses a body that starts or ends with a variable.
    assert.doesNotMatch(body, /^\{\{|\}\}[.!?]?$/u);
  }
});
