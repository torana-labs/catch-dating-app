import {cleanup, fireEvent, render, screen, waitFor} from
  "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {resetSampleMessagingStops} from
  "../../../shared/api/sampleMessagingStops";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {MessagingStopsRouteScreen} from "./MessagingStopsRouteScreen";

describe("Settings → Messages", () => {
  beforeEach(() => resetSampleMessagingStops());
  afterEach(cleanup);

  const open = async (adminRoles: string[]) => {
    const onError = vi.fn();
    const onNotice = vi.fn();
    const {wrapper} = createQueryHarness();
    render(<MessagingStopsRouteScreen adminRoles={adminRoles}
      onError={onError} onNotice={onNotice} />, {wrapper});
    const whatsapp = await screen.findByRole("switch", {name: /WhatsApp/u});
    return {onError, onNotice, whatsapp};
  };
  const checked = (name: RegExp) =>
    screen.getByRole("switch", {name}).getAttribute("aria-checked");

  it("stops one channel and starts it again", async () => {
    const {onNotice, whatsapp} = await open(["admin"]);
    expect(screen.getAllByRole("switch")).toHaveLength(5);
    expect(whatsapp.getAttribute("aria-checked")).toBe("true");
    fireEvent.click(whatsapp);
    fireEvent.click(screen.getByRole("button", {name: "Save"}));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith(
      "Saved. The stop reaches every server within ten seconds."));
    expect(checked(/WhatsApp/u)).toBe("false");
    expect(checked(/Email/u)).toBe("true");

    fireEvent.click(screen.getByRole("switch", {name: /WhatsApp/u}));
    fireEvent.click(await screen.findByRole("button", {name: "Save"}));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith(
      "Every channel is sending."));
    expect(checked(/WhatsApp/u)).toBe("true");
  });

  it("lets Support see the channels but not change them", async () => {
    await open(["support"]);
    expect(screen.queryByRole("button", {name: "Save"})).toBeNull();
    expect(screen.getByText("Only the owner or an admin changes these"))
      .toBeTruthy();
  });
});
