# Phone sign-in and profile claiming

This is the step in paper §3.5.4 where a farmer who joined a separately consented testing phase signs in with their phone number and takes over the profile a researcher prepared during the farm visit.

## How it works

1. On the sign-in screen the farmer taps **Use phone number instead**, enters the number and the SMS code.
2. The new phone account has no profile yet, so the app looks up the researcher-prepared profiles recorded under the same verified number. The number is not on the public profile: the researchers' profiling form saves it in the profile's private record and in `claimKeys/{number}`, which only the person who verified that number can read.
3. The farmer confirms "Is this you?" (or picks one, if family members share the phone).
4. In one batch, the app copies the prepared profile and its private record to the phone account and marks the original as claimed.
5. The profile stays **hidden** until the farmer turns it on in My profile, or a researcher unhides it, as the testing-phase consent allows.

The paper's design does steps 2 to 4 in a Cloud Function. Here the **security rules** check the same conditions instead:

- the researchers recorded the number Firebase verified for that profile (`claimKeys`);
- it is not yet claimed and is not a researcher account;
- the copy, and the copy of its private record, are identical to the originals except for the claim fields (nobody can raise their own verification level or roles while claiming);
- the copy and the "claimed" mark are written together.

The original email account of a claimed profile shows "This profile now signs in with a phone number" if anyone signs in to it. Researchers can delete that account in the Firebase console later.

One phone number is one Firebase account. If two family members share a phone, only one of them can sign in with it; the other keeps the researcher-made email account.

## One-time Firebase setup

1. Firebase console → Authentication → Sign-in method → enable **Phone**.
2. Project settings → your Android app → add the **SHA-1 and SHA-256** fingerprints of your debug key. Get them with:

   ```powershell
   cd android
   .\gradlew signingReport
   cd ..
   ```

3. **For testing without SMS:** Authentication → Sign-in method → Phone → *Phone numbers for testing* → add a number and code (for example `+639171112222` / `123456`). Use the same number in the researcher's profiling form. Test numbers send no SMS and cost nothing.
4. **Real SMS** (Blaze plan): Authentication → Settings → **SMS region policy** → allow the Philippines only. Each SMS sent is billed, so keep using test numbers for development and use real numbers only for the supervised testing phase.
5. Deploy the updated rules: `firebase deploy --only firestore:rules --project kalinan-app`.
6. Profiles saved before this version kept the number on the public profile. Run the one-time move once: Researcher home → Profiled Accounts → the lock icon at the top → **MOVE**. Until then, those profiles cannot be claimed.

## Trying it

1. As a researcher, profile a farmer with a test phone number (for example `09171112222`).
2. Sign out. Tap **Use phone number instead**, enter `09171112222`, then the test code.
3. The app shows the prepared profile. Tap **YES, THIS IS ME**. The marketplace opens.
4. In the researcher's Profiled Accounts list, the prepared profile now says "Moved to a phone sign-in", and the new one says "Signs in by phone (claimed)".
