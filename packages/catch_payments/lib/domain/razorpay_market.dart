/// The ISO countries Razorpay serves, exactly as the `razorpay` provider's
/// `countries` in `contracts/catalogs/payments.json`; a test keeps the two
/// equal.
const Set<String> razorpayCountries = {'IN'};

/// Whether an organizer in [countryIsoCode] can connect Razorpay.
bool offersRazorpay(String countryIsoCode) =>
    razorpayCountries.contains(countryIsoCode);
