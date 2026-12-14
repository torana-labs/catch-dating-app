import assert from "node:assert/strict";
import test from "node:test";
import {withoutRetiredMessageRoutes} from "./retiredMessageRoutes";

// Released Host builds still send SMS and RCS routes (#1060).
test("a released build's practice plan keeps only its WhatsApp route", () => {
  assert.deepEqual(withoutRetiredMessageRoutes({action: "settings",
    plan: {routes: ["organizerEventWhatsapp", "catchEventSms"],
      deliveryPolicy: {maxAttempts: 3}}}),
  {action: "settings", plan: {routes: ["organizerEventWhatsapp"],
    deliveryPolicy: {maxAttempts: 3}}});
});

test("retired route selections and cursor keys are dropped", () => {
  assert.deepEqual(withoutRetiredMessageRoutes({routes: [
    {routeId: "catchEventRcs", senderId: "rcs-1"},
    {routeId: "organizerEventWhatsapp", senderId: "wa-1"}],
  senderCursors: {catchEventSms: "s", organizerEventWhatsapp: "w"}}),
  {routes: [{routeId: "organizerEventWhatsapp", senderId: "wa-1"}],
    senderCursors: {organizerEventWhatsapp: "w"}});
});

test("other input is left exactly as sent", () => {
  const input = {text: "catchEventSms", n: 1, list: [null, 2, "x"],
    nested: {ok: true}};
  assert.deepEqual(withoutRetiredMessageRoutes(input), input);
  assert.equal(withoutRetiredMessageRoutes(null), null);
  assert.equal(withoutRetiredMessageRoutes("catchEventSms"), "catchEventSms");
});
