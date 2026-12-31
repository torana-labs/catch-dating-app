import {
  validateAdminGetSalesDemoPartnerReviewCallablePayload,
} from "../../../platform/generated/validators/adminGetSalesDemoPartnerReviewInput";
import {
  validateAdminShareSalesDemoPartnerReviewCallablePayload,
} from "../../../platform/generated/validators/adminShareSalesDemoPartnerReviewInput";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {getOwnerPartnerDemoReview, sharePartnerDemoReview, DemoDeps,
  adminGetBlueprint, adminGetCapability, adminGetInvitation,
  adminListBlueprints, adminListInvitations, advanceSession,
  getPreview, getSession, issueInvitation, reviewBlueprint,
  revokeInvitation, saveBlueprint, salesDemoSetup, startSession,
  withdrawBlueprint, createDemoContinuation,
  resumeDemoContinuation} from "./service";
import * as admin from "firebase-admin";
import {HttpsError, CallableRequest} from "firebase-functions/v2/https";
import {defineSecret} from "firebase-functions/params";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {Identity} from "./model";
import {adminOwner, demoGuests, linkHolder} from
  "../../../platform/callables/policies";
import {callableWithLimits, callableWithSecrets, checkedByHandler} from
  "../../../platform/callables/callable";

export const demoGrantKey = defineSecret("SALES_DEMO_GRANT_KEY");
function deps(): DemoDeps {
  return {db: admin.firestore(), now: () => new Date(),
    getUser: (uid) => admin.auth().getUser(uid),
    tokenKey: () => Buffer.from(demoGrantKey.value(), "base64url")};
}
function identity(request: CallableRequest<unknown>): Identity {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to try this demo.");
  }
  return {uid: request.auth.uid, token: request.auth.token};
}

/**
 * Generic unfurls and contact-gated private read; never materializes a session.
 */
export const getSalesDemoPreview = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "getSalesDemoPreview",
    policy: linkHolder("private demo link"),
    input: checkedByHandler,
    handler: async (request) => getPreview(deps(), request.data,
      request.auth ? identity(request) : undefined),
  },
);
export const startSalesDemo = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "startSalesDemo",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) =>
      startSession(deps(), identity(request), request.data),
  },
);
export const getSalesDemoSession = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "getSalesDemoSession",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) =>
      getSession(deps(), identity(request), request.data),
  },
);
export const advanceSalesDemo = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "advanceSalesDemo",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) =>
      advanceSession(deps(), identity(request), request.data),
  },
);
export const getSalesDemoSetup = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "getSalesDemoSetup",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) =>
      salesDemoSetup(deps(), identity(request), request.data, false),
  },
);
export const prepareSalesDemoFormDraft = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "prepareSalesDemoFormDraft",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) =>
      salesDemoSetup(deps(), identity(request), request.data, true),
  },
);
export const adminSaveSalesDemoBlueprint = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminSaveSalesDemoBlueprint",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) =>
      saveBlueprint(deps(), identity(request), request.data),
  },
);
export const adminReviewSalesDemoBlueprint = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminReviewSalesDemoBlueprint",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) =>
      reviewBlueprint(deps(), identity(request), request.data),
  },
);
export const adminWithdrawSalesDemoBlueprint = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminWithdrawSalesDemoBlueprint",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => withdrawBlueprint(deps(), identity(request),
      request.data),
  },
);
export const adminIssueSalesDemoInvitation = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminIssueSalesDemoInvitation",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) =>
      issueInvitation(deps(), identity(request), request.data),
  },
);
export const adminRevokeSalesDemoInvitation = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminRevokeSalesDemoInvitation",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) =>
      revokeInvitation(deps(), identity(request), request.data),
  },
);
export const adminGetSalesDemoBlueprint = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminGetSalesDemoBlueprint",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => adminGetBlueprint(deps(), identity(request),
      request.data),
  },
);
export const adminGetSalesDemoInvitation = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "adminGetSalesDemoInvitation",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => adminGetInvitation(deps(), identity(request),
      request.data),
  },
);
export const adminGetSalesDemoCapability = callableWithLimits(
  {maxInstances: 10},
  {
    name: "adminGetSalesDemoCapability",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => adminGetCapability(deps(), identity(request),
      request.data),
  },
);
export const adminListSalesDemoBlueprints = callableWithLimits(
  {maxInstances: 10},
  {
    name: "adminListSalesDemoBlueprints",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => adminListBlueprints(deps(), identity(request),
      request.data),
  },
);
export const adminListSalesDemoInvitations = callableWithLimits(
  {maxInstances: 10},
  {
    name: "adminListSalesDemoInvitations",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => adminListInvitations(deps(), identity(request),
      request.data),
  },
);

/** Bounded cleanup of expired synthetic sessions and continuations. Request
 * replay receipts live in commandReceipts and expire by its TTL policy. */
export const expireSalesDemos = onSchedule({schedule: "every 60 minutes",
  timeZone: "UTC", maxInstances: 1}, async () => {
  const db = admin.firestore();
  const cutoff = new Date().toISOString();
  const collections = [
    "salesDemoSessions",
    "salesDemoContinuations",
  ];
  for (const collection of collections) {
    const expired = await db.collection(collection)
      .where("expiresAt", "<=", cutoff).limit(200).get();
    if (expired.empty) continue;
    const batch = db.batch();
    expired.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
  }
});

export const createSalesDemoContinuation = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "createSalesDemoContinuation",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) => createDemoContinuation(
      deps(), identity(request), request.data),
  },
);
export const getSalesDemoContinuation = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "getSalesDemoContinuation",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) => resumeDemoContinuation(
      deps(), identity(request), request.data, false),
  },
);
export const prepareSalesDemoContinuationForm = callableWithSecrets(
  [demoGrantKey],
  {maxInstances: 10},
  {
    name: "prepareSalesDemoContinuationForm",
    policy: demoGuests,
    input: checkedByHandler,
    handler: async (request) => resumeDemoContinuation(
      deps(), identity(request), request.data, true),
  },
);

/**
 * Sharing a composition preview does not need the interactive credential
 * secret.
 */
export const adminGetSalesDemoPartnerReview = callableWithLimits(
  {
    maxInstances: 5, concurrency: 10, timeoutSeconds: 30,
  },
  {
    name: "adminGetSalesDemoPartnerReview",
    policy: adminOwner,
    input: validateAdminGetSalesDemoPartnerReviewCallablePayload,
    handler: async (request) =>
      getOwnerPartnerDemoReview(deps(), identity(request),
        validateCallableWithAjv(
          request, validateAdminGetSalesDemoPartnerReviewCallablePayload)),
  },
);
export const adminShareSalesDemoPartnerReview = callableWithLimits(
  {
    maxInstances: 5, concurrency: 10, timeoutSeconds: 30,
  },
  {
    name: "adminShareSalesDemoPartnerReview",
    policy: adminOwner,
    input: validateAdminShareSalesDemoPartnerReviewCallablePayload,
    handler: async (request) =>
      sharePartnerDemoReview(deps(), identity(request),
        validateCallableWithAjv(
          request, validateAdminShareSalesDemoPartnerReviewCallablePayload)),
  },
);
