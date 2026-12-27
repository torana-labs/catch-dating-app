import {cleanup, render, screen} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {OfferTransfer} from "../model/offerCheckoutModel";
import {TransferPaymentPanel} from "./TransferPaymentPanel";

const transfer: OfferTransfer = {
  method: "UPI", payee: {label: "UPI ID", value: "lanternlane@okbank"}, payeeName: "Lantern Lane",
  qrText: "upi://pay?pa=lanternlane%40okbank&am=850.00&cu=INR",
  reference: {label: "UPI reference (UTR)", hint: "12-digit UPI reference (UTR) from your UPI app"}, instructions: null,
};

afterEach(cleanup);

describe("TransferPaymentPanel", () => {
  it("opens the guest's payment app, shows the QR and copies the address", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText").mockResolvedValue();
    render(<TransferPaymentPanel amount="₹850" transfer={transfer} />);
    expect(screen.getByRole("link", {name: "Open your payment app"}).getAttribute("href")).toBe(transfer.qrText);
    expect(screen.getByRole("img", {name: "Payment QR for Lantern Lane"})).toBeTruthy();
    expect(screen.queryByText(/Enter ₹850 yourself/u)).toBeNull();
    await user.click(screen.getByRole("button", {name: "Copy"}));
    expect(write).toHaveBeenCalledWith("lanternlane@okbank");
    expect(await screen.findByRole("button", {name: "Copied"})).toBeTruthy();
    expect(screen.getByText("Then send your host the 12-digit UPI reference (UTR) from your UPI app. " +
      "Your place is confirmed once they see the payment.")).toBeTruthy();
  });

  it("asks for the amount with the organizer's own QR and offers no app link", () => {
    render(<TransferPaymentPanel amount="Rs 850" transfer={{...transfer, payee: null, qrText: "000201demo"}} />);
    expect(screen.getByText(/Enter Rs 850 yourself/u)).toBeTruthy();
    expect(screen.queryByRole("link")).toBeNull();
    expect(screen.queryByRole("button")).toBeNull();
  });

  it("shows written instructions alone and never says the guest has paid", () => {
    render(<TransferPaymentPanel amount="₹850" transfer={{...transfer, method: null, payee: null, qrText: null,
      reference: null, instructions: "Pay at the front desk."}} />);
    expect(screen.getByText("Pay at the front desk.")).toBeTruthy();
    expect(screen.queryByRole("img")).toBeNull();
    expect(screen.getByText(/confirmed once they see the payment/u)).toBeTruthy();
  });
});
