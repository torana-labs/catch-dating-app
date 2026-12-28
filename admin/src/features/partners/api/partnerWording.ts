import Ajv from "ajv";
import addFormats from "ajv-formats";
import {httpsCallable} from "../../../shared/api/httpsCallable";
import {functions} from "../../../shared/api/firebaseFunctions";
import schema from "../../../../../contracts/callable_responses/get_sales_partner_marketing_assets_response.schema.json";
import type {PartnerWordingGrant} from "./partnerRepository";

export interface PartnerWording extends PartnerWordingGrant {
  assets: Array<{assetId: string; kind: string; text: string; validUntil: string}>;
}
const ajv = new Ajv({strict: false}); addFormats(ajv);
const validate = ajv.compile<PartnerWording>(schema);

/** The exact words one permission covers. The server checks it again on every read. */
export async function readPartnerWording(grant: PartnerWordingGrant): Promise<PartnerWording> {
  const value = (await httpsCallable<unknown, unknown>(functions, "getSalesPartnerMarketingAssets")(
    {grantId: grant.grantId, expectedGrantRevision: grant.revision})).data;
  if (!validate(value) || value.grantId !== grant.grantId || value.revision !== grant.revision ||
      value.organizerId !== grant.organizerId) {
    throw new Error("This wording could not be checked. Refresh partner access, then open it again.");
  }
  return value;
}
