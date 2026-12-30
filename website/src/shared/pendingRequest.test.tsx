import {CatchButton, CatchField, CatchForm} from "@catch/web-ui";
import {act, cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {PendingRequestProvider, useGuardedRequest, usePendingRequestNavigationBlocked} from "./pendingRequest";

let guarded: ReturnType<typeof useGuardedRequest>;

function LeaveLink() {
  guarded = useGuardedRequest();
  return <CatchButton href="/host" label="Leave form" onPressed={usePendingRequestNavigationBlocked() ? null : undefined} />;
}

function Page() {
  return (
    <PendingRequestProvider>
      <LeaveLink />
      <CatchForm>
        <CatchField recipe="input" id="sibling-field" title="Sibling form field" />
      </CatchForm>
    </PendingRequestProvider>
  );
}

const formIsLocked = () => screen.getByLabelText("Sibling form field").matches(":disabled");
const linkWorks = () => screen.getByText("Leave form").closest("a")!.hasAttribute("href");
function leavingIsQuestioned() {
  const event = new Event("beforeunload", {cancelable: true});
  window.dispatchEvent(event);
  return event.defaultPrevented;
}

describe("pending request controls", () => {
  afterEach(cleanup);

  it("disables every native control inside a pending form", () => {
    const {container} = render(
      <CatchForm pending>
        <CatchField recipe="input" id="name" title="Name" />
        <CatchButton label="Submit" type="submit" onPressed={() => undefined} />
      </CatchForm>
    );

    expect(container.querySelector("form")?.getAttribute("aria-busy")).toBe("true");
    expect(screen.getByLabelText("Name").matches(":disabled")).toBe(true);
    expect(screen.getByRole("button", {name: "Submit"}).matches(":disabled")).toBe(true);
  });

  it("locks every form, link and exit while the server is answering, and lets go before a payment page opens", async () => {
    render(<Page />);
    expect([formIsLocked(), linkWorks(), leavingIsQuestioned()]).toEqual([false, true, false]);

    let answer!: (value: string) => void;
    let questionedAtHandOff: boolean | null = null;
    let booking!: Promise<unknown>;
    act(() => {
      booking = guarded(() => new Promise<string>((resolve) => {answer = resolve;}))
        // What a checkout does next is open the payment page, in the same turn.
        .then(() => {questionedAtHandOff = leavingIsQuestioned();});
    });
    expect([formIsLocked(), linkWorks(), leavingIsQuestioned()]).toEqual([true, false, true]);
    await act(async () => {answer("ready"); await booking;});
    expect(questionedAtHandOff).toBe(false);
    expect([formIsLocked(), linkWorks(), leavingIsQuestioned()]).toEqual([false, true, false]);
  });

  it("lets go when the server refuses, and waits for the last of two requests", async () => {
    render(<Page />);
    let refuse!: (error: Error) => void;
    let answer!: () => void;
    let first!: Promise<unknown>;
    let second!: Promise<unknown>;
    act(() => {
      first = guarded(() => new Promise((_resolve, reject) => {refuse = reject;})).catch(() => undefined);
      second = guarded(() => new Promise<void>((resolve) => {answer = resolve;}));
    });
    await act(async () => {refuse(new Error("full")); await first;});
    expect(leavingIsQuestioned()).toBe(true);
    await act(async () => {answer(); await second;});
    expect([formIsLocked(), leavingIsQuestioned()]).toEqual([false, false]);
  });
});
