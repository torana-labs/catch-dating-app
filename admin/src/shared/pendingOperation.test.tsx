import {CatchButton, CatchField, CatchForm} from "@catch/web-ui";
import {cleanup, render, screen, waitFor} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import {useState} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";

import {
  AdminPendingOperationProvider,
  useAdminOperationPending,
  useAdminPendingOperationGuard,
} from "./pendingOperation";

afterEach(() => cleanup());

function deferred() {
  let resolve!: () => void;
  const promise = new Promise<void>((next) => {
    resolve = next;
  });
  return {promise, resolve};
}

function PendingOperationHarness({
  pending,
  onConflictingStart,
  onSubmit,
}: {
  pending: Promise<void>;
  onConflictingStart: (started: boolean) => void;
  onSubmit: (payload: {note: string}) => void;
}) {
  const primaryOperation = useAdminPendingOperationGuard();
  const conflictingOperation = useAdminPendingOperationGuard();
  const operationPending = useAdminOperationPending();
  const [note, setNote] = useState("reviewed snapshot");

  const submit = async () => {
    const payload = {note};
    const token = primaryOperation.beginOperation();
    if (!token) return;
    onSubmit(payload);
    try {
      await pending;
    } finally {
      primaryOperation.endOperation(token);
    }
  };

  return (
    <>
      <CatchButton
        label="Start conflicting operation"
        onPressed={() => {
          const token = conflictingOperation.beginOperation();
          onConflictingStart(Boolean(token));
          if (token) conflictingOperation.endOperation(token);
        }}
      />
      <CatchForm pending={operationPending}>
        <CatchField recipe="input" title="Review note" onChanged={setNote} value={note} />
        <CatchButton label="Submit snapshot" onPressed={() => void submit()} />
      </CatchForm>
    </>
  );
}

describe("AdminPendingOperationProvider", () => {
  it("freezes the open form and rejects overlapping operations", async () => {
    const user = userEvent.setup();
    const request = deferred();
    const onConflictingStart = vi.fn();
    const onSubmit = vi.fn();

    render(
      <AdminPendingOperationProvider>
        <PendingOperationHarness
          onConflictingStart={onConflictingStart}
          onSubmit={onSubmit}
          pending={request.promise}
        />
      </AdminPendingOperationProvider>
    );

    await user.click(screen.getByRole("button", {name: "Submit snapshot"}));

    const note = screen.getByRole("textbox", {name: "Review note"});
    await waitFor(() => expect(note.matches(":disabled")).toBe(true));
    expect(screen.getByRole("button", {name: "Submit snapshot"}).matches(":disabled")).toBe(true);

    await user.click(
      screen.getByRole("button", {name: "Start conflicting operation"})
    );
    await user.type(note, "changed after submit");
    const unload = new Event("beforeunload", {cancelable: true});
    window.dispatchEvent(unload);

    expect(onConflictingStart).toHaveBeenCalledWith(false);
    expect(onSubmit).toHaveBeenCalledWith({note: "reviewed snapshot"});
    expect(note.getAttribute("value")).toBe("reviewed snapshot");
    expect(unload.defaultPrevented).toBe(true);

    request.resolve();
    await waitFor(() => expect(note.matches(":disabled")).toBe(false));
  });
});
