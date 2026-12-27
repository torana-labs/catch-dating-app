import {render, waitFor} from "@testing-library/react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {CatchContext, catchContextDefaults} from "./components/catchRootContext";
import {LottieAnimationControl} from "./motion";

const pulse = async () => ({nm: "pulse"});

const lottieMocks = vi.hoisted(() => ({
  destroy: vi.fn(),
  getDuration: vi.fn(() => 120),
  goToAndStop: vi.fn(),
  loadAnimation: vi.fn(),
}));

vi.mock("lottie-web/build/player/lottie_light", () => ({
  default: {loadAnimation: lottieMocks.loadAnimation},
}));

describe("LottieAnimationControl", () => {
  beforeEach(() => {
    lottieMocks.loadAnimation.mockReturnValue({
      // As the player does with an inline document: loaded, and the event past.
      addEventListener: () => undefined,
      isLoaded: true,
      destroy: lottieMocks.destroy,
      getDuration: lottieMocks.getDuration,
      goToAndStop: lottieMocks.goToAndStop,
    });
  });

  it("loads lazily, seeks contracted progress, and destroys the player", async () => {
    const {rerender, unmount} = render(
      <LottieAnimationControl progress={0.25} source={pulse} />
    );

    await waitFor(() => expect(lottieMocks.loadAnimation).toHaveBeenCalledTimes(1));
    expect(lottieMocks.loadAnimation).toHaveBeenCalledWith(expect.objectContaining({
      autoplay: false,
      loop: true,
      animationData: {nm: "pulse"},
      renderer: "svg",
    }));
    expect(lottieMocks.goToAndStop).toHaveBeenLastCalledWith(30, true);

    rerender(
      <LottieAnimationControl progress={0.75} source={pulse} />
    );
    expect(lottieMocks.goToAndStop).toHaveBeenLastCalledWith(90, true);

    unmount();
    expect(lottieMocks.destroy).toHaveBeenCalledTimes(1);
  });

  it("uses a stable frame when reduced motion is requested", async () => {
    render(
      <CatchContext.Provider value={{...catchContextDefaults, reducedMotion: true}}>
        <LottieAnimationControl progress={0.9} reducedMotionProgress={0.4} source={pulse} />
      </CatchContext.Provider>
    );

    await waitFor(() => expect(lottieMocks.loadAnimation).toHaveBeenCalledTimes(1));
    expect(lottieMocks.loadAnimation).toHaveBeenCalledWith(expect.objectContaining({
      autoplay: false,
    }));
    expect(lottieMocks.goToAndStop).toHaveBeenLastCalledWith(48, true);
  });
});
