import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";

const firebase = vi.hoisted(() => ({refreshGuestIdentity: vi.fn(), verifyGuestEmail: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => firebase);
import {eventUpdateEmailCopy as emailCopy} from "../../../content/eventPhotos";
import {EventUpdateEmailPanel} from "./EventUpdateEmailPanel";

const open = (page: React.ReactNode) => render(<QueryClientProvider client={new QueryClient()}>{page}</QueryClientProvider>);
const button = (name: string) => screen.findByRole("button", {name});
afterEach(cleanup);

it("asks for an email once, and says where updates go when it is confirmed", async () => {
  firebase.verifyGuestEmail.mockResolvedValue(undefined);
  firebase.refreshGuestIdentity.mockResolvedValueOnce(null).mockResolvedValueOnce("asha@example.test");
  open(<EventUpdateEmailPanel email={null} eventId="sunday" uid="asha" />);
  fireEvent.change(screen.getByLabelText(emailCopy.email), {target: {value: " asha@example.test "}});
  fireEvent.click(await button(emailCopy.send));
  fireEvent.click(await button(emailCopy.opened));
  expect(firebase.verifyGuestEmail).toHaveBeenCalledWith("asha", "asha@example.test", "sunday", window.location.pathname);
  expect(await screen.findByText(emailCopy.notYet)).toBeTruthy();
  fireEvent.click(await button(emailCopy.opened));
  expect(await screen.findByText(emailCopy.done("asha@example.test"))).toBeTruthy();
});

it("leaves a guest whose email is known alone", () => {
  const {container} = open(<EventUpdateEmailPanel email="asha@example.test" eventId="sunday" uid="asha" />);
  expect(container.textContent).toBe("");
});
