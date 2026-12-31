import {act, cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {lazyPart} from "./lazyPart";

afterEach(cleanup);
const Tool = ({name}: {name: string}) => <p>{name}</p>;

describe("lazyPart", () => {
  it("loads its code only once it is drawn, and once for every copy", async () => {
    const load = vi.fn(async () => Tool);
    const Part = lazyPart(load);
    expect(load).not.toHaveBeenCalled();
    render(<><Part name="One" /><Part name="Two" /></>);
    expect(await screen.findByText("Two")).toBeTruthy();
    expect(load).toHaveBeenCalledTimes(1);
  });

  it("draws at once when its code is already in", async () => {
    const Part = lazyPart(async () => Tool);
    await Part.preload();
    render(<Part name="Ready" />);
    expect(screen.getByText("Ready")).toBeTruthy();
  });

  it("tries a failed load once more, then leaves the part out and keeps the page", async () => {
    vi.spyOn(console, "error").mockImplementation(() => undefined);
    const flaky = vi.fn<() => Promise<typeof Tool>>().mockRejectedValueOnce(new Error("offline")).mockResolvedValue(Tool);
    const Flaky = lazyPart(flaky);
    render(<Flaky name="Second try" />);
    expect(await screen.findByText("Second try")).toBeTruthy();

    const down = vi.fn(async (): Promise<typeof Tool> => {throw new Error("offline");});
    const Down = lazyPart(down);
    render(<><Down name="Missing" /><p>The rest</p></>);
    await act(async () => {await vi.waitFor(() => expect(down).toHaveBeenCalledTimes(2));});
    expect(screen.getByText("The rest")).toBeTruthy();
    expect(screen.queryByText("Missing")).toBeNull();
  });

  it("passes on an error of the part's own", async () => {
    vi.spyOn(console, "error").mockImplementation(() => undefined);
    const Broken = lazyPart(async () => function Broken(): never {throw new Error("bug");});
    await Broken.preload();
    expect(() => render(<Broken />)).toThrow("bug");
  });
});
