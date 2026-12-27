import type {Meta, StoryObj} from "@storybook/react-vite";
import type {OfferTransfer} from "../features/eventOffers/model/offerCheckoutModel";
import {TransferPaymentPanel} from "../features/eventOffers/ui/TransferPaymentPanel";

const meta = {title: "Marketing Website/Transfer payment"} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

const transfer: OfferTransfer = {
  method: "UPI", payee: {label: "UPI ID", value: "lanternlane@okbank"}, payeeName: "Lantern Lane",
  qrText: "upi://pay?pa=lanternlane%40okbank&pn=Lantern%20Lane&am=850.00&cu=INR&tn=Trivia%20night",
  reference: {label: "UPI reference (UTR)", hint: "12-digit UPI reference (UTR) from your UPI app"}, instructions: null,
};
/** An address the guest can type, with a QR for the exact amount. */
export const Contract: Story = {parameters: {catchComponent: {id: "transfer_payment_panel",
  routeIds: ["event_offer"], states: ["address", "own-qr", "instructions"]}},
render: () => <TransferPaymentPanel amount="₹850" transfer={transfer} />};
/** The organizer's own QR, which names no amount. */
export const OwnQr: Story = {render: () => <TransferPaymentPanel amount="Rs 850" transfer={{...transfer,
  method: "Bank or wallet QR", payee: null, qrText: "00020101021129160012demo.example5802NP5912LANTERN LANE6304FA49",
  reference: {label: "Transaction ID", hint: "transaction ID from your bank or wallet app"}}} />};
/** Only the host's written instructions. */
export const Instructions: Story = {render: () => <TransferPaymentPanel amount="₹850" transfer={{...transfer,
  method: null, payee: null, qrText: null, reference: null, instructions: "Pay at the front desk before 6 PM."}} />};
