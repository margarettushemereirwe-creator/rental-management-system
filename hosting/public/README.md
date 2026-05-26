# PesaPal callback & IPN (Firebase Hosting)

These static pages are used by PesaPal:

- **pesapal_callback.html** – Shown to the user after they complete payment. You can close this and return to the MRMS app.
- **pesapal_ipn.html** – Called by PesaPal’s servers for IPN; the app registers this URL and uses the returned notification ID.

## Deploy once

From the project root:

```bash
firebase deploy --only hosting
```

Your site will be at **https://mrms-b7aa6.web.app** (or the URL shown after deploy). The app is already configured to use that base URL for callback and IPN.

After deploying, the first time a tenant taps “Pay with PesaPal”, the app will register the IPN URL with PesaPal and then create the order.
