import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {founderNoteCopy as copy} from "@content/founder";
import {FounderNote} from "./FounderNote";

afterEach(cleanup);

const photo = "/assets/marketing/home-dinner.jpg";

describe("FounderNote", () => {
  it("draws nothing until both the name and a site photo are supplied", () => {
    for (const profile of [{name: null, photo: null}, {name: "Sample Name", photo: null}, {name: null, photo}, {name: "  ", photo},
      {name: "Sample Name", photo: "https://example.com/someone.jpg"}]) {
      const {container, unmount} = render(<FounderNote id="founder" profile={profile} />);
      expect(container.innerHTML).toBe("");
      unmount();
    }
  });

  it("signs the promise with the photo and name, says we are new, and opens WhatsApp", () => {
    render(<FounderNote id="founder" profile={{name: "Sample Name", photo}} />);
    expect(screen.getByRole("region", {name: "I set up every new host myself. Message me."})).toBeTruthy();
    expect(screen.getByText(/is new\. That’s why founding hosts get 90 days free instead of 30\./u)).toBeTruthy();
    expect(screen.getByRole("img", {name: "Sample Name"})).toBeTruthy();
    expect(screen.getByText(copy.role)).toBeTruthy();
    expect(screen.getByRole("link", {name: copy.action}).getAttribute("href")).toMatch(/^https:\/\/wa\.me\//u);
  });
});
