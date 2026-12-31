import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

const firebase = vi.hoisted(() => ({
  listEventPhotos: vi.fn(), addEventPhoto: vi.fn(), removeEventPhoto: vi.fn(), reportEventPhoto: vi.fn(),
}));
vi.mock("../../../shared/firebase/firebase", () => firebase);
vi.mock("../model/preparePhoto", () => {
  let made = 0;
  return {preparePhoto: async (file: File) => file, newPhotoId: () => `new-${++made}`};
});
import {eventPhotosCopy as copy} from "../../../content/eventPhotos";
import {EventPhotos} from "./EventPhotos";

const photo = (photoId: string, over = {}) => ({photoId, thumbnailUrl: "/t.jpg", displayUrl: "/d.jpg", width: 4, height: 3,
  uploadedByUid: "someone", createdAtMillis: 0, addedBy: "guest", mine: false, status: "shown", ...over});
const album = (over = {}) => ({eventId: "sunday", organizerName: null, access: "guest", maxPhotos: 3, photos: [],
  urlsExpireAtMillis: Date.now() + 900_000, canAdd: true, guestPhotos: true, ...over});
const open = () => render(
  <QueryClientProvider client={new QueryClient()}><EventPhotos eventId="sunday" uid="asha" /></QueryClientProvider>);
const button = (name: string) => screen.findByRole("button", {name});
const pick = (...names: string[]) => fireEvent.change(document.querySelector("input[type=file]")!,
  {target: {files: names.map((name) => new File(["x"], name))}});

beforeEach(() => {
  // jsdom has no modal dialogs.
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
  for (const mock of Object.values(firebase)) mock.mockReset();
  firebase.listEventPhotos.mockResolvedValue(album());
});
afterEach(cleanup);

it("adds what fits, one after another, and keeps one that failed to try again under the same id", async () => {
  firebase.addEventPhoto.mockResolvedValueOnce(photo("new-1")).mockRejectedValueOnce(new Error("lost"));
  firebase.listEventPhotos.mockResolvedValue(album({photos: [photo("mine", {mine: true})]}));
  open();
  await button(copy.add);
  pick("a.jpg", "b.jpg", "c.jpg");
  expect(await screen.findByText(copy.uploadFailed(1))).toBeTruthy();
  expect(firebase.addEventPhoto.mock.calls.map((call) => call.slice(0, 3))).toEqual([["sunday", "asha", "new-1"], ["sunday", "asha", "new-2"]]);
  firebase.addEventPhoto.mockResolvedValueOnce(photo("new-2"));
  fireEvent.click(await button(copy.retry));
  expect(await screen.findByText(copy.full)).toBeTruthy();
  expect(firebase.addEventPhoto).toHaveBeenLastCalledWith("sunday", "asha", "new-2", expect.anything());
  expect(screen.queryByRole("button", {name: copy.add})).toBeNull();
});

it("says a refused photo can't be shared, and doesn't offer it again", async () => {
  firebase.addEventPhoto.mockRejectedValue(Object.assign(new Error("no"), {details: {reason: "photo_refused"}}));
  open();
  await button(copy.add);
  pick("a.jpg");
  expect(await screen.findByText(copy.refused(1))).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.retry})).toBeNull();
  fireEvent.click(await button(copy.dismiss));
  expect(screen.queryByText(copy.refused(1))).toBeNull();
});

it("lets a guest remove their own photo and report another's", async () => {
  firebase.listEventPhotos.mockResolvedValue(album({photos: [photo("mine", {mine: true}), photo("theirs")]}));
  firebase.removeEventPhoto.mockResolvedValue({});
  firebase.reportEventPhoto.mockResolvedValue({hidden: true});
  open();
  fireEvent.click(await button(copy.photoLabel(1, 2)));
  expect(screen.queryByRole("button", {name: copy.report})).toBeNull();
  fireEvent.click(await button(copy.remove));
  expect(firebase.removeEventPhoto).not.toHaveBeenCalled();
  fireEvent.click(await button(copy.remove));
  await waitFor(() => expect(firebase.removeEventPhoto).toHaveBeenCalledExactlyOnceWith("sunday", "mine"));
  fireEvent.click(await button(copy.photoLabel(1, 1)));
  expect(screen.queryByRole("button", {name: copy.remove})).toBeNull();
  fireEvent.click(await button(copy.report));
  fireEvent.click(await button(copy.reasons[0].label));
  expect(await screen.findByText(copy.reportedHidden)).toBeTruthy();
  expect(firebase.reportEventPhoto).toHaveBeenCalledExactlyOnceWith("sunday", "theirs", "privacy");
});

it("shows nothing to someone who wasn't there, or where there is nothing to see", async () => {
  for (const over of [{access: "none", canAdd: false}, {canAdd: false, guestPhotos: false}]) {
    firebase.listEventPhotos.mockResolvedValue(album(over));
    const {container} = open();
    await waitFor(() => expect(firebase.listEventPhotos).toHaveBeenCalled());
    expect(container.textContent).toBe("");
    cleanup();
  }
});
