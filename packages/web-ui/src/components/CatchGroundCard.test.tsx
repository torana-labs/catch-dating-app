import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchButton} from "./CatchButton";
import {CatchGroundCard} from "./CatchGroundCard";
import {CatchSurface} from "./CatchSurface";

afterEach(cleanup);

describe("CatchGroundCard", () => {
  it("holds its children on paper at the regular padding by default", () => {
    render(<CatchGroundCard data-testid="card">Share this page</CatchGroundCard>);
    const card = screen.getByTestId("card");
    expect(card.textContent).toBe("Share this page");
    expect(card.dataset).toMatchObject({ground: "paper", padding: "regular", catchTheme: "light"});
  });

  it("takes any ground, element and padding, and resolves the ink ground through the dark theme", () => {
    const {rerender} = render(
      <CatchGroundCard aria-labelledby="title" as="section" ground="indigo" padding="spacious"><h2 id="title">Claim it</h2></CatchGroundCard>,
    );
    const region = screen.getByRole("region", {name: "Claim it"});
    expect(region.dataset).toMatchObject({ground: "indigo", padding: "spacious"});
    rerender(<CatchGroundCard data-testid="card" ground="ink" padding="compact">Next up</CatchGroundCard>);
    expect(screen.getByTestId("card").dataset).toMatchObject({ground: "ink", catchTheme: "dark", padding: "compact"});
  });

  it("outlines a card only when asked, such as a white card on a white page", () => {
    const {rerender} = render(<CatchGroundCard data-testid="card" ground="white">Organiser</CatchGroundCard>);
    expect(screen.getByTestId("card").dataset.outlined).toBeUndefined();
    rerender(<CatchGroundCard data-testid="card" ground="white" outlined>Organiser</CatchGroundCard>);
    expect(screen.getByTestId("card").dataset).toMatchObject({ground: "white", outlined: "true"});
  });

  it("is its children's ground, so a button in a white card on a coloured band keeps its outline", () => {
    render(
      <CatchSurface block="band" color="tile">
        <CatchButton label="On the band" onPressed={() => undefined} variant="secondary" />
        <CatchGroundCard ground="white"><CatchButton label="In the card" onPressed={() => undefined} variant="secondary" /></CatchGroundCard>
      </CatchSurface>,
    );
    expect(screen.getByRole("button", {name: "On the band"}).dataset.on).toBe("tile");
    expect(screen.getByRole("button", {name: "In the card"}).dataset.on).toBe("ground");
  });

  it("draws a tile in an ink card for the night, not as one nested in the band behind it", () => {
    render(
      <CatchSurface block="band" color="tile">
        <CatchGroundCard ground="ink"><CatchSurface block="tile" data-testid="tile">46 of 52 came</CatchSurface></CatchGroundCard>
      </CatchSurface>,
    );
    expect(screen.getByTestId("tile").dataset.nested).toBeUndefined();
    expect(screen.getByTestId("tile").dataset.on).toBe("night");
  });
});
