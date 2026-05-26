/// PesaPal configuration (non-sensitive).
/// Sensitive keys are in [pesapal_keys.dart] (gitignored – copy from pesapal_keys_sample.dart).
library;

/// PesaPal API 3.0 base URL (live). PesaPal may only issue production keys.
const String pesapalBaseUrl = 'https://pay.pesapal.com/v3';

/// Base URL for your Firebase Hosting (callback + IPN pages).
/// After deploying: firebase deploy --only hosting
/// Your site will be at https://mrms-b7aa6.web.app (or your project's URL).
const String pesapalHostingBaseUrl = 'https://mrms-b7aa6.web.app';

/// URL where PesaPal redirects the customer after payment.
/// Uses the static page deployed to Firebase Hosting.
String get pesapalCallbackUrl => '$pesapalHostingBaseUrl/pesapal_callback.html';

/// Optional: URL if the customer cancels on PesaPal page.
String get pesapalCancellationUrl => '$pesapalHostingBaseUrl/pesapal_callback.html';

/// IPN URL registered with PesaPal (server-to-server notifications).
///
/// With IPN-driven payments, the backend should handle notifications.
String get pesapalIpnUrl =>
    'https://us-central1-mrms-b7aa6.cloudfunctions.net/pesapalIpn';

/// Submit PesaPal order and sync payment status (Firebase Auth required).
const String pesapalSubmitOrderUrl =
    'https://us-central1-mrms-b7aa6.cloudfunctions.net/pesapalSubmitOrder';
