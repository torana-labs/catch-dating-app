import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, beforeAll, expect, it, vi} from "vitest";
import {signInCopy} from "../../../content/account";
import {PublicSiteHeader} from "../../../shared/site";
import {SiteAccountProvider} from "./SiteAccountProvider";

vi.mock("../../../shared/firebase/firebaseConfig", async (original) => ({...await original<object>(), claimFirebaseConfigured: true}));
const loaded = vi.hoisted(() => ({sheet: 0}));
vi.mock("./SignInSheet", async (original) => {loaded.sheet += 1; return original();});

// jsdom has no dialogs.
beforeAll(() => {
  HTMLDialogElement.prototype.showModal ??= function showModal(this: HTMLDialogElement) {this.open = true;};
  HTMLDialogElement.prototype.close ??= function close(this: HTMLDialogElement) {this.open = false;};
});
afterEach(cleanup);

it("loads the sign-in sheet at the first press, and keeps a typed number when it closes", async () => {
  render(<QueryClientProvider client={new QueryClient()}><SiteAccountProvider><PublicSiteHeader /></SiteAccountProvider></QueryClientProvider>);
  const [signIn] = await screen.findAllByRole("button", {name: signInCopy.headerSignIn});
  expect(loaded.sheet).toBe(0);
  fireEvent.click(signIn);
  const phone = await screen.findByRole("textbox", {name: new RegExp(signInCopy.phone, "u")});
  expect(loaded.sheet).toBe(1);
  fireEvent.change(phone, {target: {value: "98765 43210"}});
  fireEvent.keyDown(phone, {key: "Escape"});
  fireEvent.click(screen.getAllByRole("button", {name: signInCopy.headerSignIn, hidden: true})[0]);
  expect((await screen.findByRole<HTMLInputElement>("textbox", {name: new RegExp(signInCopy.phone, "u")})).value).toBe("98765 43210");
});
