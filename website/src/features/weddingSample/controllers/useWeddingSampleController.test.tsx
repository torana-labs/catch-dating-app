import {act, renderHook} from "@testing-library/react";
import {beforeEach, describe, expect, it} from "vitest";
import {useWeddingSampleController} from "./useWeddingSampleController";

beforeEach(() => window.history.replaceState(null, "", "/weddings/sample/"));

describe("the sample wedding's controller", () => {
  it("keeps the open view in the address, and follows a link to another part", () => {
    const {result} = renderHook(() => useWeddingSampleController());
    expect(result.current.view).toBe("planner");
    act(() => result.current.openView("driver"));
    expect(result.current.view).toBe("driver");
    expect(window.location.hash).toBe("#driver");
    act(() => {
      window.history.replaceState(null, "", "#unknown");
      window.dispatchEvent(new HashChangeEvent("hashchange"));
    });
    expect(result.current.view).toBe("planner");
  });

  it("keeps a reply as a draft until it is sent, and forgets everything on restart", () => {
    const {result} = renderHook(() => useWeddingSampleController());
    const haldi = () => result.current.state.household.members[1].functions[1].rsvpStatus;
    act(() => result.current.reply.setResponse("sample-neel", "sample-haldi", {rsvpStatus: "attending"}));
    expect(haldi()).toBe("pending");
    expect(result.current.reply.screen).toMatchObject({dirty: true, submitted: false});
    act(() => result.current.reply.submit());
    expect(haldi()).toBe("attending");
    act(() => {
      result.current.giveRoom("shah");
      result.current.ids.add("sample-neel");
      result.current.advance();
    });
    expect(result.current.state).toMatchObject({moment: 1, ids: {"sample-neel": "submitted"}});
    act(() => result.current.restart());
    expect(result.current.state).toMatchObject({moment: 0, rooms: {}, ids: {"sample-neel": "missing"}});
    expect(haldi()).toBe("pending");
    expect(result.current.reply.screen).toMatchObject({dirty: false, submitted: false});
  });
});
