import {httpsCallable} from "../../../shared/api/httpsCallable";
import type {AdminAiFallbackTestCallCallableResponse} from
  "../../../generated/contracts/adminAiFallbackTestCallCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

export type AiFallbackTestResult = AdminAiFallbackTestCallCallableResponse;

const sampleResult: AiFallbackTestResult = {ok: true, dryRun: false, failedStep: null, refusal: null,
  httpStatus: null, modelId: "claude-haiku-5-5", inputTokens: 320, outputTokens: 30, costMicros: 1880,
  durationMs: 2400};

/** One live test call through the AI fallback's federated sign-in (a fixed, fictional request). */
export async function runAiFallbackTestCall(input: {dryRun: boolean}): Promise<AiFallbackTestResult> {
  if (dataMode() === "sample") return {...sampleResult, dryRun: input.dryRun};
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await import("../../../generated/validators/adminCallableValidators")
      .then((validators) => validators.loadAdminCallableValidators("adminAiFallbackTestCall"));
  validateAdminCallableRequest("adminAiFallbackTestCall", input);
  const result = await httpsCallable<{dryRun: boolean}, AiFallbackTestResult>(functions,
    "adminAiFallbackTestCall")(input);
  validateAdminCallableResponse("adminAiFallbackTestCall", result.data);
  return result.data;
}

const stepLabels: Record<NonNullable<AiFallbackTestResult["failedStep"]>, string> = {
  config: "Signing in to the AI service isn't set up here",
  token_mint: "Google refused to say who we are",
  token_exchange: "Anthropic refused our sign-in",
  messages_call: "The AI didn't answer",
  schema: "The AI's answer couldn't be read",
  budget: "The monthly cap or today's test limit refused it",
};

/** One plain line for the result. */
export function describeAiFallbackTest(result: AiFallbackTestResult): string {
  if (result.ok && result.dryRun) return "Sign-in works. Nothing was spent.";
  if (result.ok) {
    return `It works: ${result.modelId} answered in ${(result.durationMs / 1000).toFixed(1)} s, ` +
      `${result.inputTokens} tokens in, ${result.outputTokens} out, US$${(result.costMicros / 1_000_000).toFixed(4)}.`;
  }
  const step = result.failedStep ? stepLabels[result.failedStep] : "It failed";
  const detail = [result.httpStatus ? `HTTP ${result.httpStatus}` : null, result.refusal].filter(Boolean).join(", ");
  return detail ? `${step} (${detail}).` : `${step}.`;
}
