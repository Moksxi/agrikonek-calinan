# Switching on the Blaze features

The project `kalinan-app` is now on the Blaze plan. Three parts of the app were waiting for it:

| Feature | Needs | Until it is set up |
|---|---|---|
| Listing photos | Cloud Storage bucket and `storage.rules` | Listings show a category picture; the form says photos could not be uploaded |
| Push notifications with the app closed | The `sendPushOnNotification` Cloud Function | Notifications appear only in the in-app bell |
| Phone sign-in with real numbers | SMS, billed per message | Only the test numbers in the Firebase console work |

Do the steps in order. Every command runs in PowerShell from the project folder, `C:\Users\Aaron\Documents\agrikonek-calinan`.

## 1. Budget alert (before anything else)

Blaze is low-cost, not free: usage above the no-cost quotas is billed, and nothing is capped by default.

1. Google Cloud console (console.cloud.google.com, signed in as the billing owner) → **Billing** → **Budgets & alerts** → **Create budget**, scoped to the `kalinan-app` project.
2. Set a monthly amount the team agrees on, with alerts at 50%, 90% and 100%, sent to the billing owner and the team.
3. Write down for the paper: who owns the billing account, the budget amount, and the date Blaze was turned on (§3.4.5 has placeholders for these).

## 2. Update the app

```powershell
flutter pub get
flutter analyze
flutter test
```

`flutter analyze` should report no issues and every test should pass. `pub get` adds `url_launcher`, used by the new Call and SMS buttons.

## 3. Cloud Storage

1. Firebase console → **Storage** → **Get started**. Choose the **same location as Firestore** (Firestore Database shows it under the database name; for example `asia-southeast1`).
2. Deploy the rules:

   ```powershell
   firebase deploy --only storage --project kalinan-app
   ```

## 4. Firestore rules

The new rules move phone numbers, emails, exact farm points and device answers into a private record, and add the bid setting and price ranges.

```powershell
firebase deploy --only firestore:rules --project kalinan-app
```

Then, **once**, with the updated app on a researcher's phone: Researcher home → **Profiled Accounts** → the lock icon at the top → **MOVE**. This moves the contact details of every profile saved before this version. Until it is done, those profiles cannot be claimed by phone, and their map and distance do not show. Running it again does nothing harmful.

Older builds of the app still on other phones will fail to save new profiles or claim them under the new rules. Install the new build on every team phone.

## 5. Cloud Function for push

1. Check the Firestore location (step 3.1). If it is **not** `asia-southeast1`, change `region` in `functions/index.js` to match.
2. Deploy:

   ```powershell
   cd functions
   npm install
   npm test
   cd ..
   firebase deploy --only functions --project kalinan-app
   ```

   If the CLI asks how many days to keep container images, answer `1`; old images otherwise cost storage.
3. Firebase console → **Functions**: `sendPushOnNotification` is listed.

The function is capped at 5 instances (`maxInstances` in `functions/index.js`), which is plenty for the pilot. The laptop relay used on Spark has been removed; delete the service-account key it used: Google Cloud console → IAM & Admin → Service accounts → `firebase-adminsdk` → Keys → delete.

## 6. Real SMS for phone sign-in

1. Firebase console → Authentication → **Settings** → **SMS region policy** → **Allow** → Philippines only.
2. Keep the test numbers for development. Each real SMS is billed; use real numbers only in the supervised testing phase.

## 7. Check every feature on a phone

Use two dummy accounts (A sells, B buys) and record the date and result of each line for Table 4.4 and Table 4.7.

| # | Check | Expected |
|---|---|---|
| 1 | A posts a listing with two photos | Both photos show on the card and the detail screen; Storage has `listings/<A's uid>/…` |
| 2 | A posts with **Range** ₱40 to ₱60 | Card shows `₱40–60 / kg` |
| 3 | A posts with **Varies**, unit `pot` | Card shows `Price varies / pot` |
| 4 | A edits a listing and turns **Accept bids** off | Card shows **Fixed price**; B sees no **Place a Bid** |
| 5 | B places a bid on a listing that accepts bids, with A's app closed | A gets a push; Firestore record has `pushStatus: "sent"`; Functions → Logs has "Push processed" |
| 6 | B sends A a message, with A's app closed | A gets a push with B's name |
| 7 | A sets the language to Cebuano, B bids again | A's push is in Cebuano |
| 8 | A turns on **Allow calls and SMS** in My profile | B sees **Call** and **SMS** on A's listing; they open the dialer and messages app with A's number |
| 9 | A turns it off | The buttons disappear |
| 10 | A researcher profiles a farmer with a real number, then that farmer signs in with **Use phone number instead** | An SMS code arrives; "Is this you?" shows the profile; after **YES**, the profile is the farmer's |
| 11 | In Firestore, open a visible profile | No `phone`, `email`, `farmLocation` or device fields; only `approxLocation` (and `publicPhone` if shared) |
| 12 | Researcher announcement to everyone, with phones closed | Every farmer phone gets a push |

## 8. Run the test suites again

See `docs/TESTING.md`. The rule tests now include the private contact record, claim keys, price ranges and the bid setting.
