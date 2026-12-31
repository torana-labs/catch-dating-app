import assert from "node:assert/strict";
import {execFile} from "node:child_process";
import path from "node:path";
import test from "node:test";
import {promisify} from "node:util";

const run = promisify(execFile);
const cwd = path.resolve(__dirname, "../../../..");

test("operator alert Functions: triggers, one instance, no bound secrets",
  async () => {
    const {stdout} = await run(process.execPath, ["-e", `
      const r = require("./lib/surfaces/host/hostAlerts/runtime");
      process.stdout.write(JSON.stringify({
        support: r.alertOperatorOnSupportMessage.__endpoint,
        lead: r.alertOperatorOnSalesLead.__endpoint,
        walkthrough: r.alertOperatorOnWalkthroughBooking.__endpoint,
        claim: r.alertOperatorOnOrganizerClaim.__endpoint,
        request: r.alertOperatorOnListingRequest.__endpoint,
        summary: r.summariseOperatorAlertOverflow.__endpoint,
      }));
    `], {cwd, env: {...process.env, GCLOUD_PROJECT: "catchdates-dev"},
      timeout: 10000});
    const {support, lead, walkthrough, claim, request, summary} =
      JSON.parse(stdout);
    assert.deepEqual(support.eventTrigger.eventFilterPathPatterns, {document:
      "supportConversations/{conversationId}/messages/{messageId}"});
    assert.deepEqual(lead.eventTrigger.eventFilterPathPatterns,
      {document: "salesInboundIntents/{intentId}"});
    assert.deepEqual([walkthrough, claim, request].map((endpoint) =>
      endpoint.eventTrigger.eventFilterPathPatterns.document), [
      "walkthroughBookings/{bookingId}", "organizerClaimRequests/{requestId}",
      "takedownRequests/{requestId}"]);
    // A claim made again rewrites its document, so claims listen to writes.
    assert.match(claim.eventTrigger.eventType, /document\.v1\.written$/u);
    for (const endpoint of [support, lead, walkthrough, claim, request]) {
      assert.equal(endpoint.eventTrigger.retry, true);
      assert.equal(endpoint.maxInstances, 1);
    }
    assert.equal(summary.scheduleTrigger.schedule, "2 * * * *");
    assert.equal(summary.scheduleTrigger.retryConfig.retryCount, 0);
    // The credential comes from the pinned version the settings name.
    for (const endpoint of [support, lead, walkthrough, claim, request,
      summary]) {
      assert.deepEqual(endpoint.secretEnvironmentVariables ?? [], []);
    }
  });
