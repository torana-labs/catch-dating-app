// How a guest pays the organizer directly from a private offer: their
// address, a QR to scan and what happens next.
export const transferPaymentCopy = {
  title: "Pay {name}",
  amount: "{amount}, straight to your host",
  openApp: "Open your payment app",
  qrLabel: "Payment QR for {name}",
  scan: "Scan this in your bank or wallet app.",
  enterAmount: "Enter {amount} yourself: the code doesn’t include it.",
  samePhone: "On this phone? Save a screenshot of the code and open it in your app.",
  copy: "Copy",
  copied: "Copied",
  copyFailed: "We couldn’t copy it. Press and hold to select it.",
  instructions: "From your host",
  next: "Then send your host the {reference}. Your place is confirmed once they see the payment.",
  nextNoReference: "Then tell your host you’ve paid. Your place is confirmed once they see the payment.",
} as const;
