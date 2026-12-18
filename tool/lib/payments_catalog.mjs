// Reads contracts/catalogs/payments.json and derives everything that is not
// stated in it. Countries and currencies come from markets.json.
import fs from "node:fs";
import path from "node:path";
import {readMarketCatalog, repoRoot} from "./market_catalog.mjs";

export const paymentsCatalogPath = "contracts/catalogs/payments.json";
export const paymentsCatalogSchemaPath =
  "contracts/shared/payments_catalog.schema.json";

export function readPaymentsCatalog(root = repoRoot) {
  return JSON.parse(
    fs.readFileSync(path.join(root, paymentsCatalogPath), "utf8")
  );
}

/** The organizer types the organizer contract allows. */
export function organizerTypes(root = repoRoot) {
  const common = JSON.parse(fs.readFileSync(
    path.join(root, "contracts/shared/event_common.schema.json"), "utf8"));
  return common.definitions.organizerType.enum;
}

/** The cross-record rules a schema cannot express. */
export function paymentsCatalogErrors(catalog,
  markets = readMarketCatalog(), types = organizerTypes()) {
  const errors = [];
  const countries = new Set(markets.countries.map((c) => c.isoCode));
  for (const [id, provider] of Object.entries(catalog.providers ?? {})) {
    for (const country of provider.countries ?? []) {
      if (!countries.has(country)) {
        errors.push(`${id}: country ${country} is not in markets.json.`);
      }
    }
  }
  const abilityValues = new Map();
  for (const provider of Object.values(catalog.providers ?? {})) {
    for (const [ability, value] of Object.entries(provider.abilities ?? {})) {
      if (!abilityValues.has(ability)) abilityValues.set(ability, new Set());
      abilityValues.get(ability).add(value);
    }
  }
  const purposes = new Set();
  for (const [id, format] of Object.entries(catalog.formats ?? {})) {
    if (format.built && format.purpose === null) {
      errors.push(`${id}: a built format needs a payment purpose.`);
    }
    if (format.purpose !== null && purposes.has(format.purpose)) {
      errors.push(`${id}: purpose ${format.purpose} already has a format.`);
    }
    purposes.add(format.purpose);
    for (const [ability, values] of Object.entries(format.needs ?? {})) {
      for (const value of values) {
        if (!abilityValues.get(ability)?.has(value)) {
          errors.push(`${id}: no provider has ${ability} ${value}.`);
        }
      }
    }
  }
  const placeholders = new Set(["payee", "payeeName", "amount", "currency",
    "note"]);
  for (const [id, rail] of Object.entries(catalog.transferRails ?? {})) {
    for (const country of rail.countries ?? []) {
      if (!countries.has(country)) {
        errors.push(`${id}: country ${country} is not in markets.json.`);
      }
    }
    for (const pattern of [rail.payee?.pattern, rail.reference?.pattern]) {
      if (typeof pattern !== "string") continue;
      try {
        new RegExp(pattern, "u");
      } catch {
        errors.push(`${id}: pattern ${pattern} is not a valid expression.`);
      }
    }
    if (rail.payee && !new RegExp(rail.payee.pattern, "u")
      .test(rail.payee.example)) {
      errors.push(`${id}: the payee example does not match its pattern.`);
    }
    if (rail.qr?.kind === "generated") {
      if (!rail.payee) errors.push(`${id}: a generated QR needs a payee.`);
      const used = [...rail.qr.uriTemplate.matchAll(/\{([A-Za-z]+)\}/g)]
        .map((match) => match[1]);
      for (const name of used) {
        if (!placeholders.has(name)) {
          errors.push(`${id}: unknown QR placeholder {${name}}.`);
        }
      }
      if (!used.includes("payee")) {
        errors.push(`${id}: a generated QR must name {payee}.`);
      }
    }
  }
  const named = Object.keys(catalog.organizerTypes ?? {});
  for (const type of types) {
    if (!named.includes(type)) {
      errors.push(`organizerTypes: ${type} has no recommendation.`);
    }
  }
  for (const [type, formats] of Object.entries(catalog.organizerTypes ?? {})) {
    if (!types.includes(type)) {
      errors.push(`organizerTypes: ${type} is not an organizer type.`);
    }
    for (const format of formats) {
      if (!catalog.formats?.[format]) {
        errors.push(`organizerTypes.${type}: unknown format ${format}.`);
      }
    }
  }
  return errors;
}
