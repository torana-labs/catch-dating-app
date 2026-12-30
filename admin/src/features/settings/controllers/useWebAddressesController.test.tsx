import {act, renderHook, waitFor} from "@testing-library/react";
import {beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useWebAddressesController} from "./useWebAddressesController";

const repository = vi.hoisted(() => ({loadWebAddresses: vi.fn(), decideWebAddress: vi.fn()}));
vi.mock("../api/webAddressesRepository", () => repository);

const decision = {action: "suspend" as const, hostname: "www.moonmoth.example", generation: 1, note: "Reported"};

beforeEach(() => {
  vi.clearAllMocks();
  repository.loadWebAddresses.mockResolvedValue({domains: []});
});

async function open() {
  const onError = vi.fn();
  const onNotice = vi.fn();
  const {wrapper} = createQueryHarness();
  const {result} = renderHook(() => useWebAddressesController({onError, onNotice}), {wrapper});
  await waitFor(() => expect(result.current.addresses.isSuccess).toBe(true));
  return {onError, onNotice, result};
}

it("shows the list a decision returns, without reading it again", async () => {
  const {onNotice, result} = await open();
  const after = {domains: [{hostname: decision.hostname}]};
  repository.decideWebAddress.mockResolvedValue(after);
  await act(async () => expect(await result.current.decide(decision, "Suspended.")).toBe(true));
  await waitFor(() => expect(result.current.addresses.data).toEqual(after));
  expect(onNotice).toHaveBeenCalledWith("Suspended.");
  expect(repository.loadWebAddresses).toHaveBeenCalledTimes(1);
});

it("passes on why a decision was refused", async () => {
  const {onError, onNotice, result} = await open();
  repository.decideWebAddress.mockRejectedValue(new Error("This address changed since you opened it. Reload the list."));
  await act(async () => expect(await result.current.decide(decision, "Suspended.")).toBe(false));
  expect(onError).toHaveBeenCalledWith("This address changed since you opened it. Reload the list.");
  expect(onNotice).not.toHaveBeenCalled();
});
