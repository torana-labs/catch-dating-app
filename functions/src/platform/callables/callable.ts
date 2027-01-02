import type {ValidateFunction} from "ajv";
import {
  type CallableOptions,
  type CallableRequest,
  onCall,
} from "firebase-functions/v2/https";
import {expr, projectID} from "firebase-functions/params";
import {
  appCheckCallableOptions,
  appCheckCallableOptionsWithLimits,
  appCheckCallableOptionsWithSecrets,
} from "./callableOptions";
import {
  appCheckCallableOptionsForFormReview,
  appCheckCallableOptionsForFormUpload,
} from "../media/organizerFormUploadIdentity";
import {inPlainWords} from "./outsideService";
import {validateCallableWithAjv} from "./validation";
import type {CallablePolicy, RequestPolicy} from "./policies";

/**
 * One callable (STR-10, issue #2532). The policy and the payload validator
 * are required: a callable cannot be built without saying who may call it
 * and what it accepts.
 */
export interface CallableSpec<P, A, R> {
  /** The Function's exported name, for review and errors. */
  name: string;
  /** Who may call it; see policies.ts. */
  policy: CallablePolicy<P, A>;
  /** The generated validator for its payload contract. */
  input: ValidateFunction<P>;
  /** Shapes the raw payload before validation, such as null to {}. */
  normalize?: (data: unknown) => unknown;
  /** The work, given the validated payload and the policy's actor. */
  handle: (context: CallableContext<P, A>) => Promise<R>;
}

/** A callable with no generated contract, and who reads its payload instead. */
export interface PayloadNote {
  payload: string;
}

/** It takes no payload. */
export const noPayload: PayloadNote = {payload: "none"};
/** No generated contract yet: the handler checks each field it reads. */
export const checkedByHandler: PayloadNote = {payload: "checked by handler"};

/**
 * A callable whose handler makes every check itself, so that it stays safe
 * when an assistant door or another command calls it directly. The wrapper
 * asks what the request alone can answer (signed in, admin role) and leaves
 * the payload and the stored records to the handler, so neither is read
 * twice. The policy still names who gets in, and the Function sweep checks
 * that name against its practice people (docs/testing/function_sweep.md).
 */
export interface HandlerSpec<R> {
  /** The Function's exported name, for review and errors. */
  name: string;
  /** Who may call it; see policies.ts. */
  policy: RequestPolicy;
  /** The validator the handler applies, or a note on who reads the payload. */
  input: ValidateFunction | PayloadNote;
  /** The handler, given the request as it arrived. */
  handler: (request: CallableRequest<unknown>) => Promise<R>;
}

/** What a callable's handler receives. */
export interface CallableContext<P, A> {
  request: CallableRequest<unknown>;
  data: P;
  actor: A;
}

type AnySpec<P, A, R> = CallableSpec<P, A, R> | HandlerSpec<R>;

/**
 * Runs a callable the way its deployed Function does: the policy's request
 * check, payload validation, the policy's payload check, then the handler.
 * When a service outside stopped it, the person hears which one.
 * Tests call this to exercise the deployed path.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @param {CallableRequest} request The request.
 * @return {Promise} The handler's result.
 */
export async function runCallable<P, A, R>(spec: AnySpec<P, A, R>,
  request: CallableRequest<unknown>): Promise<R> {
  try {
    return await checkAndHandle(spec, request);
  } catch (error) {
    throw inPlainWords(error);
  }
}

async function checkAndHandle<P, A, R>(spec: AnySpec<P, A, R>,
  request: CallableRequest<unknown>): Promise<R> {
  if ("handler" in spec) {
    await spec.policy.authorizeRequest(request);
    return spec.handler(request);
  }
  const requestActor = await spec.policy.authorizeRequest(request);
  const data = validateCallableWithAjv<P>(request, spec.input,
    spec.normalize);
  const actor = spec.policy.authorizeData ?
    await spec.policy.authorizeData(request, data, requestActor) :
    requestActor;
  return spec.handle({request, data, actor});
}

const declared = new Map<string, AnySpec<never, never, unknown>>();

/**
 * Every callable this process has loaded, by name. The Function sweep reads
 * who each one says may call it.
 * @return {ReadonlyMap} The specs.
 * @internal Tests read the declared policies.
 */
export function declaredCallables():
  ReadonlyMap<string, AnySpec<never, never, unknown>> {
  return declared;
}

function serve<P, A, R>(spec: AnySpec<P, A, R>) {
  declared.set(spec.name,
    spec as unknown as AnySpec<never, never, unknown>);
  return (request: CallableRequest<unknown>) => runCallable(spec, request);
}

/**
 * Builds a callable Function with the shared App Check options. The options
 * are fixed inside the wrapper rather than passed in, because
 * tool/firebase/function_binding_intent.mjs resolves them statically and
 * refuses an options object handed to anything but a reviewed helper; it
 * lists this wrapper, so its body must remain a single onCall return.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callable<P, A, R>(spec: AnySpec<P, A, R>) {
  return onCall(appCheckCallableOptions, serve(spec));
}

/**
 * The same with runtime ceilings (`appCheckCallableOptionsWithLimits`).
 * @param {object} limits Concurrency, instances, memory and timeout.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callableWithLimits<P, A, R>(limits: Pick<CallableOptions,
  "concurrency" | "maxInstances" | "memory" | "timeoutSeconds">,
spec: AnySpec<P, A, R>) {
  return onCall(appCheckCallableOptionsWithLimits(limits), serve(spec));
}

/**
 * The same, binding Secret Manager secrets the handler reads
 * (`appCheckCallableOptionsWithSecrets`).
 * @param {Array} secrets The secrets to bind.
 * @param {object} limits Concurrency, instances and timeout.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callableWithSecrets<P, A, R>(
  secrets: NonNullable<CallableOptions["secrets"]>,
  limits: Pick<CallableOptions, "concurrency" | "maxInstances" |
    "timeoutSeconds">,
  spec: AnySpec<P, A, R>) {
  return onCall(appCheckCallableOptionsWithSecrets(secrets, limits),
    serve(spec));
}

/**
 * The same, as the service account that alone may read organizers' WhatsApp
 * access tokens.
 * @param {Array} secrets The secrets to bind.
 * @param {object} limits Concurrency, instances and timeout.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callableAsWhatsappReader<P, A, R>(
  secrets: NonNullable<CallableOptions["secrets"]>,
  limits: Pick<CallableOptions, "concurrency" | "maxInstances" |
    "timeoutSeconds">,
  spec: AnySpec<P, A, R>) {
  return onCall({
    ...appCheckCallableOptionsWithSecrets(secrets, limits),
    serviceAccount:
      expr`catch-whatsapp-reader@${projectID}.iam.gserviceaccount.com`,
  }, serve(spec));
}

/**
 * The same, as the service account that alone may sign form uploads.
 * @param {object} limits Concurrency, instances, memory and timeout.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callableAsFormUploader<P, A, R>(limits: Pick<CallableOptions,
  "concurrency" | "maxInstances" | "memory" | "timeoutSeconds">,
spec: AnySpec<P, A, R>) {
  return onCall(appCheckCallableOptionsForFormUpload(limits), serve(spec));
}

/**
 * The same, as the service account that alone may read form photos.
 * @param {object} limits Concurrency, instances, memory and timeout.
 * @param {CallableSpec|HandlerSpec} spec The callable.
 * @return {object} The Function.
 */
export function callableAsFormReviewer<P, A, R>(limits: Pick<CallableOptions,
  "concurrency" | "maxInstances" | "memory" | "timeoutSeconds">,
spec: AnySpec<P, A, R>) {
  return onCall(appCheckCallableOptionsForFormReview(limits), serve(spec));
}
