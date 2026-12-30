"use strict";

// Stand-ins for the services we don't run. A story opens the ones it needs, and
// each keeps what it was told, as the real one does: an order can be paid, a
// payment refunded, and the same repeat key gives the same answer. One that is
// told something it doesn't know throws, so a new request gets noticed here.

const {createHmac} = require("node:crypto");
const {standIns} = require("./outsideCalls.cjs");

module.exports = {openAlgolia, openGooglePlaces, openKhalti, openRazorpay, openRazorpaySignIn, openRazorpayRoute, openSecrets, openStripe, openWhatsapp};

let made = 0;
const newId = (prefix) => `${prefix}Sample${String(made += 1).padStart(8, "0")}`;

/** Answers for one host. [answer] gets the method, path, query and body. */
function standIn(host, answer) {
  standIns.set(host, async (input, init = {}) => {
    const asked = input instanceof Request ? input : new Request(String(input), {...init, signal: null, ...(init.body ? {duplex: "half"} : {})});
    const {pathname, searchParams} = new URL(asked.url);
    const {method} = asked;
    const headers = Object.fromEntries(asked.headers.entries());
    const text = await asked.text();
    const body = !text ? {} : text.startsWith("{") ? JSON.parse(text) : Object.fromEntries(new URLSearchParams(text));
    const found = await answer({method, path: pathname, query: Object.fromEntries(searchParams), headers, body});
    if (!found) throw new Error(`The ${host} stand-in knows no ${method} ${pathname}: add it to providers.cjs`);
    return Response.json(found);
  });
}

/** Secret Manager. Each secret starts with one version, named as records name them. */
function openSecrets(values, project = process.env.GCLOUD_PROJECT) {
  const kept = new Map();
  const parent = (secret) => `projects/${project}/secrets/${secret}`;
  const save = (at, text) => {
    const versions = kept.get(at) ?? kept.set(at, []).get(at);
    versions.push({text, on: true});
    return `${at}/versions/${versions.length}`;
  };
  for (const [secret, value] of Object.entries(values)) save(parent(secret), typeof value === "string" ? value : JSON.stringify(value));
  const find = (name) => {
    const [, at, version] = /^(.*)\/versions\/(latest|\d+)$/u.exec(name) ?? [];
    const versions = kept.get(at) ?? [];
    const number = version === "latest" ? versions.length : Number(version);
    if (!versions[number - 1]?.on) throw Object.assign(new Error("Secret version not found."), {code: 5});
    return {name: `${at}/versions/${number}`, version: versions[number - 1]};
  };
  standIns.set("secretmanager.googleapis.com", async (method, request) => {
    if (method === "accessSecretVersion") {
      const {name, version} = find(request.name);
      return [{name, payload: {data: Buffer.from(version.text)}}];
    }
    if (method === "addSecretVersion") return [{name: save(request.parent, Buffer.from(request.payload.data).toString("utf8"))}];
    if (method === "disableSecretVersion") {
      const {name, version} = find(request.name);
      version.on = false;
      return [{name}];
    }
    throw new Error(`The Secret Manager stand-in knows no ${method}: add it to providers.cjs`);
  });
  return {version: (secret, number = 1) => `${parent(secret)}/versions/${number}`};
}

/** Razorpay: orders, the payments made on them, and refunds. */
function openRazorpay({accountId, webhookSecret}) {
  const orders = new Map(), payments = new Map(), subscriptions = new Map(), refunds = new Map(), byKey = new Map();
  const list = (items) => ({entity: "collection", count: items.length, items});
  standIn("api.razorpay.com", ({method, path, query, headers, body}) => {
    const [, kind, id, more] = /^\/v1\/(orders|payments|refunds|subscriptions)(?:\/(\w+))?(?:\/(\w+))?$/u.exec(path) ?? [];
    if (kind === "orders" && method === "POST" && !id) {
      const order = {id: newId("order_"), entity: "order", amount: body.amount, currency: body.currency, receipt: body.receipt, status: "created"};
      orders.set(order.id, order);
      return order;
    }
    if (kind === "subscriptions" && method === "POST" && !id) {
      const subscription = {id: newId("sub_"), entity: "subscription", plan_id: body.plan_id, status: "created", current_start: null, current_end: null, start_at: body.start_at ?? null, ended_at: null, paid_count: 0,
        notes: body.notes, short_url: "https://rzp.io/i/sample"};
      subscriptions.set(subscription.id, subscription);
      return subscription;
    }
    if (kind === "subscriptions") {
      const subscription = subscriptions.get(id);
      if (more === "cancel" && !body.cancel_at_cycle_end) Object.assign(subscription, {status: "cancelled", ended_at: Math.floor(Date.now() / 1000)});
      return subscription;
    }
    if (kind === "orders" && !id) return list([...orders.values()].filter(({receipt}) => receipt === query.receipt));
    if (kind === "orders" && more === "payments") return list([...payments.values()].filter(({order_id: on}) => on === id));
    if (kind === "orders") return orders.get(id);
    if (kind === "payments" && more === "refund") {
      const key = headers["x-refund-idempotency"];
      if (byKey.has(key)) return byKey.get(key);
      const payment = payments.get(id);
      const refund = {id: newId("rfnd_"), entity: "refund", payment_id: id, amount: body.amount, currency: payment.currency, status: "processed"};
      Object.assign(payment, {amount_refunded: payment.amount_refunded + body.amount, status: "refunded"});
      byKey.set(key, refund), refunds.set(refund.id, refund);
      return refund;
    }
    if (kind === "payments") return payments.get(id);
    return kind === "refunds" ? refunds.get(id) : null;
  });
  return {
    refunds: () => [...refunds.values()],
    /** The member approves every open subscription, and the first charge goes through. */
    approve: (endsAt) => subscriptions.forEach((subscription) => Object.assign(subscription, {status: "active", paid_count: 1, current_start: Math.floor(Date.now() / 1000), current_end: Math.floor(endsAt / 1000)})),
    /** The guest pays, and Razorpay writes to our web address about it. */
    pay: (orderId) => {
      const order = orders.get(orderId);
      const payment = {id: newId("pay_"), entity: "payment", order_id: orderId, amount: order.amount, currency: order.currency, status: "captured", captured: true, amount_refunded: 0,
        fee: Math.round(order.amount * 0.02), tax: 0};
      order.status = "paid";
      payments.set(payment.id, payment);
      const raw = JSON.stringify({entity: "event", account_id: accountId, event: "payment.captured", payload: {payment: {entity: payment}}});
      return {payment, webhook: {raw, headers: {"content-type": "application/json", "x-razorpay-event-id": newId("event"),
        "x-razorpay-signature": createHmac("sha256", webhookSecret).update(raw).digest("hex")}}};
    },
  };
}

/** Stripe Checkout: sessions, the payment made in one, and refunds. */
function openStripe() {
  const open = (account, status, entries) => Object.assign(account, {requirements: {entries},
    configuration: {merchant: {capabilities: {card_payments: {status, status_details: []}, stripe_balance: {payouts: {status, status_details: []}}}}}});
  const sessions = new Map(), intents = new Map(), refunds = new Map(), byKey = new Map();
  const accounts = new Map();
  /** An account shows a part of itself only when asked for it. */
  const shown = (account, parts) => ({...account, ...Object.fromEntries(["configuration.merchant", "defaults", "identity", "requirements"].filter((part) => !parts.includes(part)).map((part) => [part.split(".")[0], null]))});
  const once = (key, make) => byKey.get(key) ?? byKey.set(key, make()).get(key);
  standIn("api.stripe.com", ({method, path, query, headers, body}) => {
    const [, kind, id] = /^\/v1\/(checkout\/sessions|payment_intents|refunds)(?:\/(\w+))?$/u.exec(path) ?? [];
    if (path === "/v2/core/accounts") {
      const account = {id: newId("acct_"), object: "v2.core.account", identity: {country: body.identity.country}, defaults: body.defaults, requirements: null, configuration: null};
      accounts.set(account.id, account);
      open(account, "restricted", [{awaiting_action_from: "user", description: "representative.dob", errors: [], minimum_deadline: {status: "currently_due"}}]);
      return shown(account, body.include);
    }
    if (path.startsWith("/v2/core/accounts/")) return shown(accounts.get(path.split("/")[4]), Object.entries(query).filter(([key]) => /^include\[\d+\]$/u.test(key)).map(([, part]) => part));
    if (path === "/v2/core/account_links") return {object: "v2.core.account_link", account: body.account, url: "https://connect.stripe.com/setup/sample", expires_at: new Date(Date.now() + 300000).toISOString()};
    if (method === "POST" && !id) {
      return once(headers["idempotency-key"] ?? newId("key"), () => {
        if (kind === "checkout/sessions") {
          const session = {id: newId("cs_test_"), object: "checkout.session", client_reference_id: body.client_reference_id, amount_total: Number(body["line_items[0][price_data][unit_amount]"]),
            currency: body["line_items[0][price_data][currency]"], payment_status: "unpaid", status: "open", payment_intent: null, metadata: {},
            expires_at: Number(body.expires_at), url: "https://checkout.stripe.com/c/pay/sample"};
          sessions.set(session.id, session);
          return session;
        }
        if (kind === "refunds") {
          const intent = intents.get(body.payment_intent);
          const refund = {id: newId("re_"), object: "refund", payment_intent: intent.id, amount: Number(body.amount), currency: intent.currency, status: "succeeded"};
          intent.latest_charge.amount_refunded += refund.amount;
          refunds.set(refund.id, refund);
          return refund;
        }
        return null;
      });
    }
    if (kind === "checkout/sessions" && !id) {
      const data = [...sessions.values()].filter((session) => !query.payment_intent || session.payment_intent === query.payment_intent);
      return {object: "list", data, has_more: false};
    }
    if (kind === "checkout/sessions") {
      const session = sessions.get(id);
      return session && {...session, payment_intent: intents.get(session.payment_intent) ?? null};
    }
    return {payment_intents: intents, refunds}[kind]?.get(id);
  });
  return {
    refunds: () => [...refunds.values()],
    /** The organizer gives Stripe the last thing it asked for. */
    finish: (accountId) => open(accounts.get(accountId), "active", []),
    /** The guest pays on Stripe's page. */
    pay: (sessionId) => {
      const session = sessions.get(sessionId);
      const intent = {id: newId("pi_"), object: "payment_intent", amount: session.amount_total, currency: session.currency, status: "succeeded",
        latest_charge: {id: newId("ch_"), amount_refunded: 0, balance_transaction: {fee: 60, currency: session.currency}}};
      intents.set(intent.id, intent);
      Object.assign(session, {payment_intent: intent.id, payment_status: "paid", status: "complete"});
      return intent;
    },
  };
}

/** Razorpay's sign-in page, and what we set up on the account someone signs in to. */
function openRazorpaySignIn(accountId) {
  let token = 0;
  standIn("auth.razorpay.com", ({body}) => {
    token += 1;
    return {token_type: "Bearer", access_token: `sample-access-${token}`, refresh_token: `sample-refresh-${token}`, public_token: "rzp_test_oauth_Sample0002", expires_in: 7776000,
      ...(body.grant_type === "authorization_code" ? {razorpay_account_id: accountId} : {})};
  });
  let webhook = null;
  standIn("api.razorpay.com", ({method, path, body}) => {
    if (method === "POST" && path === `/v2/accounts/${accountId}/webhooks`) webhook = {id: newId("hook"), entity: "webhook", active: true, secret_exists: true, owner_type: "merchant", owner_id: accountId.slice(4), url: body.url, events: body.events};
    return path.startsWith(`/v2/accounts/${accountId}/webhooks`) ? webhook : null;
  });
}

/** Razorpay Route, where we open an account for an organizer. */
function openRazorpayRoute() {
  const accountId = newId("acc_"), productId = newId("acc_prd_"), stakeholders = [];
  let status = "requested";
  standIn("api.razorpay.com", ({method, path, body}) => {
    const at = path.replace(accountId, ":account").replace(productId, ":product");
    if (at === "/v2/accounts" && method === "POST") return {id: accountId, type: "route", status: "created", email: body.email};
    if (at === "/v2/accounts/:account") return {id: accountId, type: "route", status: "created"};
    if (at === "/v2/accounts/:account/stakeholders") {
      if (method === "POST") stakeholders.push({id: newId("sth_"), name: body.name});
      return method === "POST" ? stakeholders.at(-1) : {entity: "collection", count: stakeholders.length, items: stakeholders};
    }
    if (at.startsWith("/v2/accounts/:account/products")) return {id: productId, account_id: accountId, product_name: "route", activation_status: status, requirements: status === "activated" ? [] : [{field_reference: "settlements.account_number", reason_code: "document_missing", status: "required"}]};
    return null;
  });
  return {activate: () => void (status = "activated"), stakeholders: () => stakeholders.length};
}

/** Khalti: takes every key but one. */
function openKhalti(refused) {
  standIns.set("dev.khalti.com", async (_, {headers}) => String(new Headers(headers).get("authorization")).includes(refused) ?
    Response.json({detail: "Invalid token.", status_code: 401}, {status: 401}) : Response.json({purchase_order_id: ["This field is required."], error_key: "validation_error"}, {status: 400}));
}

/** WhatsApp's own service, taking whatever we send. */
function openWhatsapp() {
  const sent = [];
  standIn("graph.facebook.com", ({method, path, body}) => {
    if (method !== "POST" || !path.endsWith("/messages")) return null;
    const id = newId("wamid.");
    sent.push({id, body});
    return {messaging_product: "whatsapp", contacts: [{input: body.to, wa_id: body.to}], messages: [{id}]};
  });
  return {sent};
}

/** Google's place search: one hall. */
function openGooglePlaces() {
  standIn("places.googleapis.com", ({path}) => path.endsWith(":autocomplete") ?
    {suggestions: [{placePrediction: {placeId: "sample-place", text: {text: "Sample Hall, 1 Sample Street"}, structuredFormat: {mainText: {text: "Sample Hall"}, secondaryText: {text: "1 Sample Street"}}}}]} :
    {id: "sample-place", displayName: {text: "Sample Hall"}, formattedAddress: "1 Sample Street", location: {latitude: 22.7, longitude: 75.8}, addressComponents: []});
}

/** Algolia's search: nothing found, in as many lists as were asked for. */
function openAlgolia(appId) {
  standIn(`${appId}.algolia.net`.toLowerCase(), ({body}) => ({results: (body.requests ?? []).map(() => ({hits: [], nbHits: 0, page: 0, nbPages: 0, hitsPerPage: 20}))}));
}
