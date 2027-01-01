import {cleanup, render} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchAppCaptureImage} from "./CatchAppCaptureImage";
import {CatchHeroImage} from "./CatchHeroImage";
import {CatchPictureProvider} from "./catchPictureContext";
import {CatchPlanCard} from "./CatchPlanCard";

afterEach(cleanup);
const image = (container: HTMLElement) => container.querySelector("img")!;
const plan = {date: {weekday: "Fri", day: "12", month: "Sep"}, detail: "Khar", href: "/events/x/", label: "Dinners", posterLabel: "Dinner", price: "Free", title: "Supper"} as const;

describe("smaller copies of a picture", () => {
  it("loads a picture as it is without a provider, or when it has no copies", () => {
    const capture = <CatchAppCaptureImage alt="" height={1748} src="/a.png" width={804} />;
    expect(image(render(capture).container).hasAttribute("srcset")).toBe(false);
    const none = image(render(<CatchPictureProvider sources={() => undefined}>{capture}</CatchPictureProvider>).container);
    expect([none.getAttribute("src"), none.hasAttribute("srcset"), none.hasAttribute("sizes")]).toEqual(["/a.png", false, false]);
  });

  it("gives the browser the copies and the width each widget draws at", () => {
    const sources = vi.fn((src: string, width?: number) => `${src}.320 320w, ${src}.${width ?? "own"} 804w`);
    const draw = (node: React.ReactNode) => image(render(<CatchPictureProvider sources={sources}>{node}</CatchPictureProvider>).container);
    const lazy = draw(<CatchAppCaptureImage alt="" height={1748} size="md" src="/a.png" width={804} />);
    // A lazy picture loads after layout, so the browser reads its real width.
    expect([lazy.getAttribute("srcset"), lazy.getAttribute("sizes")]).toEqual(["/a.png.320 320w, /a.png.804 804w", "auto, 330px"]);
    const eager = draw(<CatchAppCaptureImage alt="" height={1748} loading="eager" size="hero" src="/a.png" width={804} />);
    expect(eager.getAttribute("sizes")).toBe("(width < 600px) 230px, 360px");
    expect(draw(<CatchHeroImage imageUrl="/b.jpg" />).getAttribute("sizes")).toBe("100vw");
    expect(draw(<CatchPlanCard {...plan} photoUrl="/c.jpg" />).getAttribute("sizes")).toMatch(/^auto, /);
  });

  it("names the copies before the picture, so the browser never starts on the full one", () => {
    const {container} = render(<CatchPictureProvider sources={(src) => `${src}.320 320w`}><CatchHeroImage imageUrl="/b.jpg" /></CatchPictureProvider>);
    const names = image(container).getAttributeNames();
    expect(names.indexOf("srcset")).toBeLessThan(names.indexOf("src"));
  });
});
