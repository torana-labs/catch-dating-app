import {CatchButton, CatchField, CatchForm} from "@catch/web-ui";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {
  PendingRequestProvider,
  usePendingRequestNavigationBlocked,
  usePendingRequestRegistration,
} from "./pendingRequest";

function PendingRequest({pending}: {pending: boolean}) {
  usePendingRequestRegistration(pending);
  const blocked = usePendingRequestNavigationBlocked();
  return <CatchButton href="/host" label="Leave form" onPressed={blocked ? null : undefined} />;
}

function Page({pending}: {pending: boolean}) {
  return (
    <PendingRequestProvider>
      <PendingRequest pending={pending} />
      <CatchForm>
        <CatchField recipe="input" id="sibling-field" title="Sibling form field" />
      </CatchForm>
    </PendingRequestProvider>
  );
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

  it("locks every form and guards leaving the page while any request is pending", async () => {
    const {rerender} = render(<Page pending />);

    await waitFor(() => expect(screen.getByLabelText("Sibling form field").matches(":disabled")).toBe(true));
    const beforeUnload = new Event("beforeunload", {cancelable: true});
    fireEvent(window, beforeUnload);
    expect(beforeUnload.defaultPrevented).toBe(true);

    rerender(<Page pending={false} />);
    await waitFor(() => expect(screen.getByLabelText("Sibling form field").matches(":disabled")).toBe(false));
    const afterSettle = new Event("beforeunload", {cancelable: true});
    fireEvent(window, afterSettle);
    expect(afterSettle.defaultPrevented).toBe(false);
  });
});
