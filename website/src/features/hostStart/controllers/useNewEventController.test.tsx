import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {scriptedHostStart} from "../../../stories/fixtures/hostStart";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import {provideHostStartClient} from "../model/hostStartClientContext";
import {emptyNewEvent, newEventProblems} from "../model/newEvent";
import {useNewEventController} from "./useNewEventController";

afterEach(cleanup);

describe("a new event draft", () => {
  it("sends a tidy name and place, and only one request for a double press", async () => {
    const {client, planned} = scriptedHostStart();
    const onSaved = vi.fn();
    const {result} = renderHook(() => useNewEventController({organizerId: "orgRunners", format: null, canImport: false, onSaved}), {
      wrapper: ({children}: {children: ReactNode}) => <WebsiteQueryProvider>{provideHostStartClient(client, children)}</WebsiteQueryProvider>});
    act(() => {
      result.current.set("format", "dinner");
      result.current.set("name", "  Long   Table Supper ");
      result.current.set("date", "2099-01-03");
      result.current.set("time", "20:00");
      result.current.set("place", " Brindle Café ");
    });
    act(() => result.current.submit());
    act(() => result.current.submit());
    await waitFor(() => expect(onSaved).toHaveBeenCalledTimes(1));
    expect(planned.map(({call}) => call)).toEqual(["preview", "save"]);
    expect(planned[0]!.input).toEqual({organizerId: "orgRunners", name: "Long Table Supper", localDate: "2099-01-03", localStartTime: "20:00",
      activity: "dinner", venueName: "Brindle Café"});
    // An account with several organizers never reaches the link.
    act(() => result.current.showLink());
    expect(result.current.mode).toBe("typed");
  });

  it("takes today, and refuses a passed day or a missing time", () => {
    const now = new Date(2026, 11, 31, 22, 0);
    const event = {...emptyNewEvent, format: "dinner" as const, name: "Supper", date: "2026-12-31", time: "23:00"};
    expect(newEventProblems(event, now)).toEqual({});
    expect(newEventProblems({...event, date: "2026-12-30", time: ""}, now)).toEqual({date: "datePast", time: "timeRequired"});
  });
});
