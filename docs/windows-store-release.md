# Releasing the Windows app from your phone

This works like Android and iPhone. You open GitHub on your phone, press one button, and the
robot builds the Windows app and sends it to the Microsoft Store for you.

Workflow name in GitHub: **Release to Microsoft Store** (Actions tab).

## What the button does

You pick one of three choices:

| Choice | What happens | Who sees it |
| --- | --- | --- |
| draft | Builds the app and puts it in Partner Center as a draft. Nothing is sent for checking. | Only you, in Partner Center |
| flight | Sends it to a small Windows test group (our TestFlight for Windows). | Only the testers in that group |
| production | Sends it to everyone. You must also type the word `release`. | Everyone |

Test first, always: run **flight**, check it on a real Windows PC, and only then run **production**.
If you forget to type `release`, nothing is sent.

The version number goes up by itself on every run (like the Android version code), so you never
edit a version by hand. It is 1.0.(1000 + run number), for example 1.0.1002, so it always stays above
the versions uploaded by hand (the last was 1.0.3).

## What only you can do (one time, about 20 minutes, best on a laptop)

Claude cannot do these because they need your Microsoft sign-in. Claude will never accept
agreements, pay, or see your secret.

### Part A. Give GitHub permission to talk to the Store

1. Open Partner Center (partner.microsoft.com/dashboard) and sign in with the account that owns the
   Nasar Pte Ltd developer account.
   The account has no Microsoft Entra directory yet (checked 12 Dec 2026: Account settings > Tenants
   shows none), and User management asks you to sign in with one. So first, one time: **Account
   settings > Tenants > Create Microsoft Entra ID**. This makes a new directory and a new admin
   sign-in for Nasar Pte Ltd. Keep that sign-in safe, then sign in with it under User management.
2. Go to **Account settings > User management > Microsoft Entra applications**
   (some screens call it Azure AD applications).
3. Press **Add Microsoft Entra application**, then **Create Microsoft Entra application**. Name it
   `GitHub Store release`. For Reply URL type `https://prayertimes.asia`. Give it the **Manager**
   role. Press Create.
4. Open the new application. Copy the **Tenant ID** and **Client ID** shown there.
5. Press **Add new key**. Copy the **Key** at once. Microsoft shows it only one time. This is your
   Client secret.
6. Find your **Seller ID** (Account settings > Developer settings, or Identifiers). It is 97707040.
7. In GitHub open the repo > **Settings > Secrets and variables > Actions > New repository secret**
   and add four secrets with exactly these names:
   - `AZURE_AD_TENANT_ID` = the Tenant ID
   - `AZURE_AD_APPLICATION_CLIENT_ID` = the Client ID
   - `AZURE_AD_APPLICATION_SECRET` = the Key
   - `SELLER_ID` = 97707040
8. Never paste these into a chat or a file in the repo. Delete any note you made of the Key.

The Key runs out after some time (Partner Center shows the date next to it). Put a reminder in your
calendar for a month before. When it runs out, repeat step 5 and replace the secret.

Microsoft says you must be signed in as a Manager who is also a **global administrator** of the
Microsoft Entra directory attached to the account to do step 3. If your sign-in is only a normal
user, ask the person who is the global admin (see part E).

### Part B. Make the Windows test group (flight)

1. Partner Center > Prayer Times Asia > **Package flights** > create a **flight group** (for example
   `Timekeepers Windows`). Add the Microsoft accounts (email addresses) of your testers.
2. Create a **package flight** for that group. Copy its **Flight ID**.
3. In GitHub: **Settings > Secrets and variables > Actions > Variables > New repository variable**
   named `MSSTORE_FLIGHT_ID` with the Flight ID.

### Part C. Using it from your phone

1. GitHub app or github.com > the repo > **Actions** > **Release to Microsoft Store** > **Run workflow**.
2. Choose `flight`. Press Run. Wait for the green tick (about 15 to 25 minutes).
3. Microsoft checks it, then your testers update from the Microsoft Store.
4. When the test is good, run it again with `production`, type `release`, and choose the rollout
   (100 means everyone, 10 means one in ten first).

## Good to know

- The first submission was done by hand and the app must be **live in the Store** before this button
  can update it. Until Microsoft approves submission 1, run only `draft` to test the plumbing.
- Microsoft's command line tool for this only supports **free** apps. Ours is free, so fine.
- The package is unsigned on purpose. The Store signs it for us.
- A new send replaces any unfinished draft in Partner Center. Do not edit the listing text in Partner
  Center and press this button at the same moment.

## Part D. If a run fails

Open the run in GitHub and read the red step.

- "Missing secrets": part A is not finished or a name is spelled differently.
- "No test group yet": part B is not finished.
- "Access denied" or "unauthorized" at Sign in to Partner Center: the Key expired, was copied wrong,
  or the application does not have the Manager role.
- "version must be higher" or a package error: tell Claude, paste the red text.

## Part E. If the Partner Center sign-in loops (the Entra step)

Microsoft's own sign-in help page does not describe loops, so these are common fixes, not
guaranteed. Try them in order:

1. Use a private (incognito) window with only one tab, and a laptop or desktop rather than the phone.
2. Clear cookies for `partner.microsoft.com`, `login.microsoftonline.com` and `microsoft.com`, then try again.
3. Check which account you sign in with. A personal account (hotmail or outlook) and a work account
   can look the same. User management needs the **work account of the Nasar Pte Ltd directory**.
   Try the nasarpteltd account first. If you only ever sign in with a personal account, ask the
   director to open Partner Center and add you as a Manager and global admin, or to do part A for
   you (she only needs to do steps 3 to 5 and send you nothing but the three values through a safe
   channel, not a chat).
4. Sign in at `entra.microsoft.com` first with the same account. If that works, go back to Partner
   Center and open User management in the same window.
5. If still stuck: open a support ticket without signing in at `partner.microsoft.com/support`.
   Microsoft says this is allowed when you cannot sign in at all.
6. As a last resort the button still helps. Run it with `draft` and the finished file also appears
   under the run's Artifacts (`windows-store-package`). Upload that file by hand in Partner Center.

## What is not proven yet

This was written from Microsoft's documentation and has not been run, because the API keys do not
exist yet. The first real run will show any small surprise, for example whether the Store accepts the
unsigned `.msix` through the API in the same way as through the website, and whether the manual
publish setting is kept. Run `draft` first.
