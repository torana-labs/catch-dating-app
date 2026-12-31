import {act, renderHook} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {hostPricingFacts} from "@content/pricing";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {usePlaybookPhoneBarController} from "./usePlaybookPhoneBarController";

vi.mock("../../../shared/site/siteTracking", async (original) => ({...await original<typeof import("../../../shared/site/siteTracking")>(), trackSiteCtaClick: vi.fn()}));
afterEach(() => vi.unstubAllGlobals());

describe("usePlaybookPhoneBarController", () => {
  it("shows the bar, with the standard free days, on a page with no start button of its own", () => {
    vi.stubGlobal("IntersectionObserver", class { observe() {} disconnect() {} });
    const {result} = renderHook(() => usePlaybookPhoneBarController("pricing"));
    expect(result.current.concealed).toBe(false);
    expect(result.current.start.label).toBe(`Start free for ${hostPricingFacts.trialDays} days`);
  });

  it("shows the bar in a browser that cannot watch the page's buttons", () => {
    vi.stubGlobal("IntersectionObserver", undefined);
    expect(renderHook(() => usePlaybookPhoneBarController("pricing")).result.current.concealed).toBe(false);
  });

  it("measures its two buttons apart from the page's own", () => {
    const {result} = renderHook(() => usePlaybookPhoneBarController("host_run_clubs"));
    act(() => {
      result.current.start.onClick();
      result.current.trackWhatsapp("https://wa.me/1");
    });
    expect(vi.mocked(trackSiteCtaClick).mock.calls).toEqual([
      ["playbook_host_run_clubs_phone_bar_start", "/host/start/"],
      ["playbook_host_run_clubs_phone_bar_whatsapp", "https://wa.me/1"],
    ]);
  });
});
