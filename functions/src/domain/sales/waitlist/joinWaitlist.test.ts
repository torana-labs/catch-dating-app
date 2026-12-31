import assert from "node:assert/strict";
import {BRAND} from "../../../platform/generated/brand";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import * as admin from "firebase-admin";
import {
  joinWaitlist, createJoinWaitlistHandler,
  normalizeHostApplication,
  normalizeMarketingAnalytics,
  normalizeMarketingAttribution,
  normalizeProgrammeApplication,
  normalizeWaitlistRole,
  waitlistSubmissionId,
  resolveWaitlistCorsOrigin,
  waitlistAllowedOrigins,
  whatsappAppNoticeId,
  whatsappLaunchNoticeId,
} from "./joinWaitlist";
import type {JoinWaitlistHTTPRequest} from
  "../../../platform/generated/joinWaitlistHttpRequest";
import type {JoinWaitlistHTTPResponse} from
  "../../../platform/generated/joinWaitlistHttpResponse";
import {contractValidator} from "../../../platform/testing/contractTestValidators";

const validateJoinWaitlistHTTPRequest =
  contractValidator<JoinWaitlistHTTPRequest>("JoinWaitlistHTTPRequest");
const validateJoinWaitlistHTTPResponse =
  contractValidator<JoinWaitlistHTTPResponse>("JoinWaitlistHTTPResponse");

const contractRoot = fs.existsSync(path.resolve(process.cwd(), "contracts")) ?
  path.resolve(process.cwd(), "contracts") :
  path.resolve(process.cwd(), "..", "contracts");

function readFixture(relativePath: string): unknown {
  return JSON.parse(
    fs.readFileSync(path.resolve(contractRoot, relativePath), "utf8")
  );
}

test(
  "join waitlist schemas cover member, host, and runner compatibility",
  () => {
    for (const fixture of [
      "fixtures/valid/join_waitlist_request_member.json",
      "fixtures/valid/join_waitlist_request_host.json",
      "fixtures/valid/join_waitlist_request_runner_compatibility.json",
      "fixtures/valid/join_waitlist_request_whatsapp.json",
      "fixtures/valid/join_waitlist_request_weddings.json",
      "fixtures/valid/join_waitlist_request_weddings_started.json",
      "fixtures/valid/join_waitlist_request_host_phone_only.json",
      "fixtures/valid/join_waitlist_request_whatsapp_city_id.json",
      "fixtures/valid/join_waitlist_request_whatsapp_city_other.json",
      "fixtures/valid/join_waitlist_request_whatsapp_app_launch.json",
    ]) {
      assert.equal(validateJoinWaitlistHTTPRequest(readFixture(fixture)), true);
    }
    for (const fixture of [
      "fixtures/invalid/join_waitlist_request_missing_city.json",
      "fixtures/invalid/join_waitlist_request_member_missing_email.json",
      "fixtures/invalid/join_waitlist_request_whatsapp_host.json",
      "fixtures/invalid/join_waitlist_request_whatsapp_marketing_unset.json",
      "fixtures/invalid/join_waitlist_request_weddings_member.json",
      "fixtures/invalid/join_waitlist_request_host_missing_contact.json",
      "fixtures/invalid/join_waitlist_request_city_id_not_catalog_shape.json",
      "fixtures/invalid/join_waitlist_request_unknown_city_source.json",
      "fixtures/invalid/join_waitlist_request_whatsapp_new_plans_city.json",
    ]) {
      assert.equal(
        validateJoinWaitlistHTTPRequest(readFixture(fixture)), false, fixture);
    }
  }
);

test("WhatsApp launch notices store the consented phone per city",
  async (context) => {
    if (!admin.apps.length) {
      admin.initializeApp({projectId: "demo-sales-intent"});
    }
    const database = admin.firestore();
    const records = new Map<string, Record<string, unknown>>();
    type TransactionRunner = (tx: unknown) => Promise<unknown>;
    context.mock.method(database,
      "runTransaction",
      async (run: TransactionRunner) => {
        const writes: Array<{path: string; value: Record<string, unknown>}> =
          [];
        const tx = {
          get: async (ref: {path: string}) => ({
            exists: records.has(ref.path),
            data: () => records.get(ref.path),
          }),
          create: (ref: {path: string}, value: Record<string, unknown>) => {
            assert.equal(records.has(ref.path), false);
            writes.push({path: ref.path, value});
          },
          update: (ref: {path: string}, value: Record<string, unknown>) => {
            assert.equal(records.has(ref.path), true);
            writes.push({path: ref.path,
              value: {...records.get(ref.path), ...value}});
          },
          set: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.push({path: ref.path, value});
          },
        };
        await run(tx);
        for (const write of writes) records.set(write.path, write.value);
      });
    const body = readFixture(
      "fixtures/valid/join_waitlist_request_whatsapp.json") as
      Record<string, unknown>;
    const whatsapp = body.whatsapp as Record<string, unknown>;
    let attempt = 0;
    const submit = async (payload: unknown) => {
      let status = 0;
      let result: unknown;
      const response = {
        set: () => undefined,
        status: (value: number) => {
          status = value; return response;
        },
        json: (value: unknown) => {
          result = value; return response;
        },
        send: () => undefined,
      };
      await joinWaitlist({method: "POST",
        body: payload,
        ip: `synthetic-whatsapp-test-${++attempt}`,
        get: () => undefined} as never, response as never);
      return {status, result};
    };

    assert.deepEqual(await submit({...body,
      whatsapp: {...whatsapp, phone: "+91 98123-45678"}}),
    {status: 200, result: {ok: true, alreadyJoined: false}});
    const id = whatsappLaunchNoticeId("+919812345678", "Pune");
    const notice = records.get(`launchWaitlist/${id}`)!;
    assert.equal(notice.channel, "whatsapp");
    assert.equal(notice.phone, "+919812345678");
    assert.equal(notice.city, "Pune");
    assert.equal(notice.email, null);
    assert.equal(notice.fullName, null);
    assert.equal(notice.status, "pending");
    const consents = notice.consents as
      Record<string, Record<string, unknown>>;
    assert.equal(consents.launchNotice.granted, true);
    assert.equal(consents.launchNotice.channel, "whatsapp");
    assert.equal(consents.marketing.granted, false);
    assert.equal(consents.marketing.consentVersion, "city-launch-whatsapp-v1");
    assert.equal(
      [...records.keys()].some((key) =>
        key.startsWith("marketingConversionEvents/")),
      false);

    // Asking again updates the same request; a choice made later replaces it.
    assert.deepEqual(await submit({...body,
      whatsapp: {...whatsapp, marketing: true}}),
    {status: 200, result: {ok: true, alreadyJoined: true}});
    const again = records.get(`launchWaitlist/${id}`)!;
    assert.equal(
      (again.consents as typeof consents).marketing.granted, true);
    assert.equal(again.status, "pending");

    // What they would come to is kept when they say, and a later request
    // that says nothing about it leaves it alone.
    assert.equal("interests" in again, false);
    await submit({...body, whatsapp: {...whatsapp,
      interests: ["runs", "dinners"]}});
    await submit(body);
    assert.deepEqual(records.get(`launchWaitlist/${id}`)!.interests,
      ["runs", "dinners"]);

    // Another city is its own request.
    await submit({...body, city: "Jaipur"});
    assert.equal([...records.keys()].filter(
      (key) => key.startsWith("launchWaitlist/")).length, 2);

    // The guest app's notice is its own row, purpose and source, with the
    // new-plans choice recorded separately and off unless ticked.
    assert.deepEqual(await submit({...body, whatsapp: {...whatsapp,
      notice: "appLaunch", newPlans: true, interests: ["runs"],
      consentVersion: "app-launch-whatsapp-v1"}}),
    {status: 200, result: {ok: true, alreadyJoined: false}});
    const app = records.get(
      `launchWaitlist/${whatsappAppNoticeId("+919812345678", "Pune")}`)!;
    assert.equal(app.notice, "appLaunch");
    assert.deepEqual(app.interests, ["runs"]);
    const appConsents = app.consents as typeof consents;
    assert.equal(appConsents.launchNotice.purpose, "appLaunchNotice");
    assert.equal(appConsents.launchNotice.source, "website_app_notify");
    assert.equal(appConsents.newPlans.purpose, "cityNewPlans");
    assert.equal(appConsents.newPlans.granted, true);
    assert.equal(appConsents.marketing.granted, false);
    // The city-opening notice for the same number and city is untouched.
    assert.equal((records.get(`launchWaitlist/${id}`)!
      .consents as typeof consents).launchNotice.purpose, "cityLaunchNotice");
    assert.equal(records.get(`launchWaitlist/${id}`)!.notice, "cityLaunch");

    const before = records.size;
    for (const rejected of [
      {...body, whatsapp: {...whatsapp, newPlans: true}},
      {...body, whatsapp: {...whatsapp, phone: "98123"}},
      {...body, role: "host"},
      {...body, city: ""},
      {...body, whatsapp: {...whatsapp, launchNotice: false}},
      {...body, whatsapp: {...whatsapp, marketing: undefined}},
      {...body, whatsapp: {...whatsapp, interests: ["karaoke"]}},
    ]) {
      assert.equal((await submit(rejected)).status, 400);
    }
    assert.equal(records.size, before);
  });

test("a launch notice records its catalog city and counts each person " +
  "once per city", async (context) => {
  if (!admin.apps.length) {
    admin.initializeApp({projectId: "demo-sales-intent"});
  }
  const database = admin.firestore();
  const records = new Map<string, Record<string, unknown>>();
  const counted: string[] = [];
  context.mock.method(database, "runTransaction",
    async (run: (tx: unknown) => Promise<unknown>) => {
      const writes: Array<[string, Record<string, unknown>]> = [];
      await run({
        get: async (ref: {path: string}) => {
          assert.equal(writes.length, 0, "every read precedes the writes");
          return {exists: records.has(ref.path),
            data: () => records.get(ref.path)};
        },
        create: (ref: {path: string}, value: Record<string, unknown>) => {
          assert.equal(records.has(ref.path), false);
          writes.push([ref.path, value]);
        },
        update: (ref: {path: string}, value: Record<string, unknown>) => {
          writes.push([ref.path, {...records.get(ref.path), ...value}]);
        },
        set: (ref: {path: string}, value: Record<string, unknown>) => {
          if (ref.path.startsWith("cityInterest/")) counted.push(ref.path);
          writes.push([ref.path, value]);
        },
      });
      for (const [key, value] of writes) records.set(key, value);
    });
  const body = readFixture(
    "fixtures/valid/join_waitlist_request_whatsapp_city_id.json") as
    Record<string, unknown>;
  let attempt = 0;
  const submit = async (payload: unknown) => {
    let status = 0;
    let result: unknown;
    const response = {set: () => undefined,
      status: (value: number) => {
        status = value; return response;
      },
      json: (value: unknown) => {
        result = value; return response;
      },
      send: () => undefined};
    await joinWaitlist({method: "POST", body: payload,
      ip: `synthetic-city-interest-${++attempt}`,
      get: () => undefined} as never, response as never);
    return {status, result};
  };

  assert.equal((await submit(body)).status, 200);
  const notice = records.get(`launchWaitlist/${
    whatsappLaunchNoticeId("+919812345678", "Pune")}`)!;
  assert.equal(notice.cityId, "in-mh-pune");
  assert.equal(notice.countryIsoCode, "IN");
  assert.equal(notice.citySource, "network_guess");
  assert.equal(notice.cityOther, null);
  assert.deepEqual(counted, ["cityInterest/in-mh-pune"]);
  const markers = [...records.keys()]
    .filter((key) => key.startsWith("cityInterestMarkers/"));
  assert.equal(markers.length, 1);
  assert.equal(markers[0].includes("9812345678"), false,
    "the marker id never carries the number");

  // Asking again for the same city counts once.
  assert.equal((await submit({...body, citySource: "picked"})).status, 200);
  assert.deepEqual(counted, ["cityInterest/in-mh-pune"]);

  // A city the catalog does not have counts under its country's Other.
  const other = readFixture(
    "fixtures/valid/join_waitlist_request_whatsapp_city_other.json");
  assert.equal((await submit(other)).status, 200);
  assert.deepEqual(counted,
    ["cityInterest/in-mh-pune", "cityInterest/other-in"]);

  const before = records.size;
  for (const rejected of [
    {...body, cityId: "in-xx-atlantis"},
    {...body, cityId: "in-mh-pune", countryIsoCode: "NP"},
    {...body, cityId: null},
  ]) {
    assert.equal((await submit(rejected)).status, 400);
  }
  assert.equal(records.size, before);
});

test("join waitlist response schema distinguishes success and errors", () => {
  assert.equal(
    validateJoinWaitlistHTTPResponse(
      readFixture("fixtures/valid/join_waitlist_response_success.json")
    ),
    true
  );
  assert.equal(
    validateJoinWaitlistHTTPResponse(
      readFixture("fixtures/valid/join_waitlist_response_error.json")
    ),
    true
  );
  assert.equal(
    validateJoinWaitlistHTTPResponse(
      readFixture("fixtures/invalid/join_waitlist_response_missing_ok.json")
    ),
    false
  );
});

test("waitlistAllowedOrigins includes production custom domains", () => {
  const origins = waitlistAllowedOrigins("catch-dating-app-64e51");

  assert.equal(origins.has(BRAND.web.origin), true);
  assert.equal(origins.has(BRAND.web.wwwOrigin), true);
  assert.equal(origins.has("http://127.0.0.1:5175"), true);
  assert.equal(origins.has("http://127.0.0.1:4187"), true);
  assert.equal(
    origins.has("https://catch-dating-app-64e51.web.app"),
    true
  );
});

test("waitlistAllowedOrigins scopes non-prod projects", () => {
  const origins = waitlistAllowedOrigins("catchdates-dev");

  assert.equal(origins.has("https://catchdates-dev.web.app"), true);
  assert.equal(origins.has("https://catchdates-dev.firebaseapp.com"), true);
  assert.equal(origins.has(BRAND.web.origin), false);
});

test("resolveWaitlistCorsOrigin rejects unknown origins", () => {
  assert.equal(
    resolveWaitlistCorsOrigin(
      "https://attacker.example",
      "catch-dating-app-64e51"
    ),
    null
  );
});

test("normalizeWaitlistRole maps legacy runner to member", () => {
  assert.equal(normalizeWaitlistRole("runner"), "member");
  assert.equal(normalizeWaitlistRole("member"), "member");
  assert.equal(normalizeWaitlistRole("host"), "host");
});

test("normalizeMarketingAttribution keeps known campaign fields", () => {
  const attribution = normalizeMarketingAttribution({
    firstTouch: {
      capturedAt: "2026-06-02T00:00:00.000Z",
      landingPath: "/?utm_source=meta&utm_campaign=mumbai",
      landingUrl: `${BRAND.web.origin}/?utm_source=meta`,
      referrer: "https://instagram.com/",
      values: {
        fbclid: "fb-1",
        ignored: "drop-me",
        utm_campaign: "mumbai_hosts",
        utm_source: "meta",
      },
    },
    lastTouch: {
      values: {
        gclid: "google-click",
      },
    },
  });

  assert.deepEqual(attribution, {
    firstTouch: {
      capturedAt: "2026-06-02T00:00:00.000Z",
      landingPath: "/?utm_source=meta&utm_campaign=mumbai",
      landingUrl: `${BRAND.web.origin}/?utm_source=meta`,
      referrer: "https://instagram.com/",
      values: {
        fbclid: "fb-1",
        utm_campaign: "mumbai_hosts",
        utm_source: "meta",
      },
    },
    lastTouch: {
      capturedAt: null,
      landingPath: null,
      landingUrl: null,
      referrer: null,
      values: {
        gclid: "google-click",
      },
    },
  });
});

test("normalizeMarketingAnalytics keeps consent and event metadata", () => {
  assert.deepEqual(
    normalizeMarketingAnalytics({
      consent: {
        analytics: true,
        choice: "accepted",
        marketing: true,
        updatedAt: "2026-06-02T00:00:00.000Z",
      },
      eventId: "waitlist_123",
      formVariant: "member",
      pagePath: "/?utm_source=meta",
      pageTitle: "Catch",
      submittedAt: "2026-06-02T00:01:00.000Z",
    }),
    {
      consent: {
        analytics: true,
        choice: "accepted",
        marketing: true,
        updatedAt: "2026-06-02T00:00:00.000Z",
      },
      eventId: "waitlist_123",
      formVariant: "member",
      pagePath: "/?utm_source=meta",
      pageTitle: "Catch",
      submittedAt: "2026-06-02T00:01:00.000Z",
    }
  );
});

test("normalizeHostApplication keeps bounded operating fields", () => {
  assert.equal(Object.hasOwn(normalizeHostApplication({
    organizationName: "Existing enquiry",
  })!, "eventPricing"), false, "legacy packets retain their replay hash");
  assert.deepEqual(
    normalizeHostApplication({
      organizationName: "  Saffron Table  ",
      organizationType: "Venue",
      operatingCity: "Mumbai",
      communityLink: "https://example.com/events",
      formats: ["Dinner", "Dinner", "Singles mixer"],
      eventCadence: "Monthly",
      eventPricing: "paid",
      nextEventName: "Long table no. 1",
      nextEventDate: "2026-06-21",
      eventLocation: "Bandra",
      expectedCapacity: "24",
      bookingPlatform: "Luma",
      guestListFormat: "CSV",
      priceRange: "₹1,000–₹2,000",
      admissionModel: "Request to join",
      waitlistPlan: "Ranked timed offers",
      paymentReadiness: "Need Catch payment onboarding",
      eventSuccessModules: [
        "Attendance and live roster",
        "Private catch window",
      ],
      hostGoals: "Improve review quality",
      operatingNotes: "Need help with arrival flow",
      ignored: "drop me",
    }),
    {
      organizationName: "Saffron Table",
      organizationType: "Venue",
      operatingCity: "Mumbai",
      communityLink: "https://example.com/events",
      formats: ["Dinner", "Singles mixer"],
      eventCadence: "Monthly",
      eventPricing: "paid",
      nextEventName: "Long table no. 1",
      nextEventDate: "2026-06-21",
      eventLocation: "Bandra",
      expectedCapacity: "24",
      bookingPlatform: "Luma",
      guestListFormat: "CSV",
      priceRange: "₹1,000–₹2,000",
      admissionModel: "Request to join",
      waitlistPlan: "Ranked timed offers",
      paymentReadiness: "Need Catch payment onboarding",
      eventSuccessModules: [
        "Attendance and live roster",
        "Private catch window",
      ],
      hostGoals: "Improve review quality",
      operatingNotes: "Need help with arrival flow",
    }
  );
});

test("normalizeHostApplication drops empty payloads", () => {
  assert.equal(normalizeHostApplication({formats: []}), null);
  assert.equal(normalizeHostApplication(null), null);
});


test("host intents preserve changes and exact retries", async (context) => {
  if (!admin.apps.length) admin.initializeApp({projectId: "demo-sales-intent"});
  const database = admin.firestore();
  const records = new Map<string, Record<string, unknown>>();
  let committedWrites = 0;
  type TransactionRunner = (tx: unknown) => Promise<unknown>;
  context.mock.method(database,
    "runTransaction",
    async (run: TransactionRunner) => {
      const writes: Array<{path: string; value: Record<string, unknown>}> = [];
      const tx = {
        get: async (ref: {path: string}) => ({exists: records.has(ref.path),
          data: () => records.get(ref.path)}),
        create: (ref: {path: string}, value: Record<string, unknown>) => {
          assert.equal(records.has(ref.path), false);
          writes.push({path: ref.path, value});
        },
        update: (ref: {path: string}, value: Record<string, unknown>) => {
          assert.equal(records.has(ref.path), true);
          writes.push({path: ref.path,
            value: {...records.get(ref.path),
              ...value}});
        },
        set: (ref: {path: string}, value: Record<string, unknown>) => {
          writes.push({path: ref.path, value});
        },
      };
      await run(tx);
      for (const write of writes) records.set(write.path, write.value);
      committedWrites += writes.length;
    });
  const body = readFixture("fixtures/valid/join_waitlist_request_host.json") as
    Record<string, unknown>;
  body.email = "synthetic-intent@example.test";
  const analytics = body.analytics as Record<string, unknown>;
  let attempt = 0;
  const submit = async (payload: unknown) => {
    let status = 0;
    let result: unknown;
    const response = {
      set: () => undefined,
      status: (value: number) => {
        status = value; return response;
      },
      json: (value: unknown) => {
        result = value; return response;
      },
      send: () => undefined,
    };
    await joinWaitlist({method: "POST",
      body: payload,
      ip: `synthetic-intent-test-${++attempt}`,
      get: () => undefined} as never, response as never);
    return {status, result};
  };
  const first = await submit(body);
  const firstReceipt = (first.result as {
    hostLead: {eventId: string; isNew: boolean};
  }).hostLead;
  assert.match(firstReceipt.eventId, /^host_lead_[0-9]{13}_[a-f0-9-]{36}$/);
  assert.equal(firstReceipt.isNew, true);
  assert.deepEqual(first, {status: 200,
    result: {ok: true, alreadyJoined: false, hostLead: firstReceipt}});
  const count = committedWrites;
  assert.deepEqual(await submit(body), first);
  assert.equal(committedWrites, count);
  const changed = {...body, city: "Different City"};
  assert.equal((await submit(changed)).status, 409);
  assert.equal(committedWrites, count);
  const next = {...changed,
    analytics: {...analytics,
      eventId: "distinct-submission"}};
  assert.deepEqual(
    await submit(next), {status: 200, result: {ok: true, alreadyJoined: true,
      hostLead: {...firstReceipt, isNew: false}}});
  assert.equal(
    [...records.keys()].filter(
      (key) => key.startsWith("salesInboundIntents/")).length,
    2);
  assert.equal(
    [...records.keys()].filter(
      (key) => key.startsWith("launchWaitlist/")).length,
    1);
  assert.equal(
    [...records.keys()].some((key) => key.startsWith("organizers/")), false);
  const captured =
    [...records.values()].filter(
      (row) => row.classification === "sales_private");
  assert.deepEqual(
    captured.map((row) => row.city), [body.city, "Different City"]);

  // An existing attendee is still a new Host acquisition.
  const attendeeEmail = "prior-attendee@example.test";
  const attendeeId = Buffer.from(attendeeEmail).toString("base64url");
  records.set(`launchWaitlist/${attendeeId}`, {role: "member"});
  const hostResult = await submit({...body, email: attendeeEmail});
  const accepted = hostResult.result as {alreadyJoined: boolean;
    hostLead: {isNew: boolean; eventId: string}};
  assert.equal(accepted.alreadyJoined, true);
  assert.equal(accepted.hostLead.isNew, true);
  assert.notEqual(accepted.hostLead.eventId, firstReceipt.eventId);

  // A pre-receipt enquiry carries the migrated not-new lead, so a later
  // member-role overwrite never turns it into a new acquisition.
  const preReceiptLead = "host_lead_1700000000000_" +
    "0d5f7c2a-1b3e-4c5d-8e9f-0a1b2c3d4e5f";
  records.get(`launchWaitlist/${attendeeId}`)!.hostLead =
    {eventId: preReceiptLead, isNew: false};
  records.get(`launchWaitlist/${attendeeId}`)!.role = "member";
  const revisit = await submit({...body, email: attendeeEmail,
    analytics: {...analytics, eventId: "pre-receipt-host-revisit"}});
  assert.equal(revisit.status, 200, JSON.stringify(revisit));
  assert.deepEqual((revisit.result as typeof accepted).hostLead,
    {eventId: preReceiptLead, isNew: false});

  const beforeTrap = committedWrites;
  const trap = await submit({...body, website: "bot"});
  assert.deepEqual(trap.result, {ok: true, alreadyJoined: false});
  assert.equal(committedWrites, beforeTrap);
});


test("Host intake keeps the campaign on the Sales record, with consent",
  async (context) => {
    if (!admin.apps.length) {
      admin.initializeApp({projectId: "demo-sales-intent"});
    }
    const database = admin.firestore();
    const priorProject = process.env.GCLOUD_PROJECT;
    process.env.GCLOUD_PROJECT = "catch-dating-app-64e51";
    context.after(() => {
      if (priorProject === undefined) delete process.env.GCLOUD_PROJECT;
      else process.env.GCLOUD_PROJECT = priorProject;
    });
    const records = new Map<string, Record<string, unknown>>();
    context.mock.method(database, "runTransaction",
      async (run: (tx: unknown) => Promise<unknown>) => {
        const writes = new Map<string, Record<string, unknown>>();
        await run({
          get: async (ref: {path?: string}) => ref.path ?
            {exists: records.has(ref.path),
              data: () => records.get(ref.path!)} : {size: 0},
          create: (ref: {path: string}, value: Record<string, unknown>) => {
            assert.equal(records.has(ref.path), false);
            writes.set(ref.path, value);
          },
          set: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.set(ref.path, value);
          },
          update: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.set(ref.path, {...records.get(ref.path), ...value});
          },
        });
        for (const [key, value] of writes) records.set(key, value);
      });
    const handler = createJoinWaitlistHandler({});
    const original = readFixture(
      "fixtures/valid/join_waitlist_request_host.json") as
      Record<string, unknown>;
    const now = Date.now();
    const touch = {capturedAt: new Date(now).toISOString(),
      landingPath: "/host/", landingUrl: `${BRAND.web.origin}/host/`,
      referrer: null, values: {utm_source: "google", utm_medium: "cpc",
        utm_campaign: "host_acquisition_2026", gclid: "synthetic-click"}};
    const consent = {choice: "analytics", analytics: true, marketing: false,
      updatedAt: new Date(now - 1000).toISOString()};
    const body = {...original, email: "synthetic-labelled-host@example.test",
      analytics: {...original.analytics as object, consent},
      attribution: {firstTouch: touch, lastTouch: touch}};
    let status = 0;
    let result: {hostLead?: {eventId: string; isNew: boolean}} = {};
    const response = {set: () => undefined,
      status: (value: number) => {
        status = value; return response;
      },
      json: (value: typeof result) => {
        result = value;
      }, send: () => undefined};
    await handler({method: "POST", body, ip: "synthetic-labelled-host",
      get: (key: string) => key === "origin" ? BRAND.web.origin :
        key === "user-agent" ? "Synthetic Host browser" : undefined,
    } as never, response as never);
    assert.equal(status, 200);
    assert.equal(result.hostLead?.isNew, true);
    const intent = [...records.entries()].find(([key]) =>
      key.startsWith("salesInboundIntents/"))![1];
    assert.deepEqual(intent.hostLead, result.hostLead);
    const labels = {capturedAt: touch.capturedAt, landingPath: "/host/",
      values: {utm_source: "google", utm_medium: "cpc",
        utm_campaign: "host_acquisition_2026"}};
    assert.deepEqual(intent.acquisitionAttribution, {
      consentedAt: consent.updatedAt,
      firstTouch: labels, lastTouch: labels});
    assert.equal([...records.entries()].find(([key]) =>
      key.startsWith("launchWaitlist/"))![1].marketingAttribution, null);
    assert.equal([...records.keys()].some((key) =>
      key.startsWith("hostAcquisition")), false);
  });


test("normalizeProgrammeApplication keeps only answered fields", () => {
  assert.equal(normalizeProgrammeApplication({tools: []}), null);
  assert.deepEqual(normalizeProgrammeApplication({
    planningCompany: "  Meher   Shah Weddings ", weddingDate: "12 Dec",
    functions: 5, hotels: 99, teamSize: 24.5, wants: ["Door", "Door"],
  }), {planningCompany: "Meher Shah Weddings", functions: 5,
    wants: ["Door"]});
  assert.equal(waitlistSubmissionId("", "+919000000015"),
    `phone_${Buffer.from("+919000000015").toString("base64url")}`);
  assert.equal(waitlistSubmissionId("a@example.test", "+919000000015"),
    Buffer.from("a@example.test").toString("base64url"));
});

test("a phone-only weddings application becomes a programme intent",
  async (context) => {
    if (!admin.apps.length) {
      admin.initializeApp({projectId: "demo-sales-intent"});
    }
    const validateIntent = contractValidator(
      "SalesInboundIntentsDocument");
    const database = admin.firestore();
    const records = new Map<string, Record<string, unknown>>();
    type TransactionRunner = (tx: unknown) => Promise<unknown>;
    context.mock.method(database, "runTransaction",
      async (run: TransactionRunner) => {
        const writes: Array<[string, Record<string, unknown>]> = [];
        await run({
          get: async (ref: {path?: string}) => ref.path ?
            {exists: records.has(ref.path),
              data: () => records.get(ref.path!)} : {size: 0},
          create: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.push([ref.path, value]);
          },
          update: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.push([ref.path, {...records.get(ref.path), ...value}]);
          },
          set: (ref: {path: string}, value: Record<string, unknown>) => {
            writes.push([ref.path, value]);
          },
        });
        for (const [path, value] of writes) records.set(path, value);
      });
    const submit = async (payload: unknown, ip: string) => {
      let status = 0;
      let result: unknown;
      const response = {
        set: () => undefined,
        status: (value: number) => {
          status = value; return response;
        },
        json: (value: unknown) => {
          result = value; return response;
        },
        send: () => undefined,
      };
      await joinWaitlist({method: "POST", body: payload, ip,
        get: () => undefined} as never, response as never);
      return {status, result};
    };
    const body = readFixture(
      "fixtures/valid/join_waitlist_request_weddings.json") as
      Record<string, unknown>;
    const accepted = await submit({...body, phone: "+91 90000 00015"},
      "synthetic-weddings-1");
    assert.equal(accepted.status, 200);
    const waitlistKey =
      `launchWaitlist/${waitlistSubmissionId("", "+919000000015")}`;
    assert.equal(records.get(waitlistKey)?.phone, "+919000000015");
    assert.equal(records.get(waitlistKey)?.email, null);
    assert.equal(records.get(waitlistKey)?.programme, "weddings");
    const [intent] = [...records.entries()]
      .filter(([key]) => key.startsWith("salesInboundIntents/"))
      .map(([, row]) => row);
    assert.equal(intent.programme, "weddings");
    assert.equal(intent.phone, "+919000000015");
    assert.equal(intent.email, null);
    assert.deepEqual(intent.programmeApplication,
      body.programmeApplication);
    const stored = {...intent,
      createdAt: admin.firestore.Timestamp.now(),
      updatedAt: admin.firestore.Timestamp.now()};
    assert.equal(validateIntent(stored), true,
      JSON.stringify(validateIntent.errors));
    // Without email or phone, there is no way to reply.
    const {phone: _phone, ...noContact} = body;
    assert.equal(_phone, "+919000000015");
    assert.equal((await submit(noContact, "synthetic-weddings-2")).status, 400);
    assert.equal((await submit({...body, phone: "12345"},
      "synthetic-weddings-3")).status, 400);

    // Step one alone is saved as started, then finished on the same record.
    records.clear();
    const intents = () => [...records.entries()]
      .filter(([key]) => key.startsWith("salesInboundIntents/"));
    const first = readFixture(
      "fixtures/valid/join_waitlist_request_weddings_started.json") as
      Record<string, unknown>;
    const start = await submit(first, "synthetic-weddings-4");
    assert.equal(start.status, 200);
    assert.equal(intents().length, 1);
    const [path, begun] = intents()[0];
    const answers = begun.programmeApplication as Record<string, unknown>;
    assert.equal(answers.stage, "started");
    assert.equal(begun.programmeFinishedAt, undefined);
    // Changed answers at step one replace the older ones.
    await submit({...first, city: "Jaipur"}, "synthetic-weddings-4");
    assert.equal(intents().length, 1);
    assert.equal(records.get(path)?.city, "Jaipur");
    // Staff may link it before it is finished; finishing keeps the link.
    records.set(path, {...records.get(path), status: "linked",
      organizerId: "organizer-a", linkedBy: "staff-a", linkRequestId: "link-a",
      linkedAt: admin.firestore.Timestamp.now()});
    // Starting never uses up the three sends an hour a finish needs.
    for (let i = 0; i < 4; i += 1) {
      await submit({...first, city: "Jaipur"}, "synthetic-weddings-4");
    }
    const finish = await submit(body, "synthetic-weddings-4");
    assert.deepEqual([finish.status, finish.result], [200, start.result]);
    assert.equal(intents().length, 1);
    const finished = records.get(path)!;
    assert.deepEqual(finished.programmeApplication,
      body.programmeApplication);
    assert.equal(finished.organizerId, "organizer-a");
    assert.equal(finished.city, "Udaipur");
    assert.ok(finished.programmeFinishedAt);
    const now = admin.firestore.Timestamp.now();
    assert.equal(validateIntent({...finished, createdAt: now, updatedAt: now,
      programmeFinishedAt: now}), true, JSON.stringify(validateIntent.errors));
    // A first step that arrives late, and an exact retry, change nothing.
    await submit(first, "synthetic-weddings-5");
    await submit(body, "synthetic-weddings-5");
    assert.deepEqual(records.get(path), finished);
    // A finished application still cannot be overwritten.
    assert.equal((await submit({...body, city: "Jaipur"},
      "synthetic-weddings-5")).status, 409);
  });
