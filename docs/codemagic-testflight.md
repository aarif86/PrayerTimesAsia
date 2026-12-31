# TestFlight builds on Codemagic (trial)

Why: GitHub gives us 5 Mac jobs at once, so TestFlight builds wait in line. Codemagic has its own Mac machines.

Rules kept: manual start only, upload to TestFlight only (never submit to review or the store), GitHub still does tests, store submissions still need owner "release".

Owner setup (once, about 10 minutes, in the Codemagic website):
1. Sign up free at codemagic.io with the GitHub account and add the repo aarif86/prayertimesasia.
2. Team settings > Integrations > App Store Connect: add the Apple API key (same key as the GitHub secret APPLE_API_KEY_*), name it exactly `PrayerTimesAsia`.
3. Start new build, workflow "iPhone to TestFlight", branch main.

Known risks (untested until the first run): Codemagic creates its own Apple distribution certificate (Apple allows 3, check Certificates in the developer account); the Watch profiles must have their capabilities; the TestFlight words job (testflight-words in release.yml) is not run from Codemagic, run the "TestFlight words" workflow on GitHub after the build is processed.

Signing (found on the first run): Apple allows only one Distribution certificate, so Codemagic cannot make its own. Upload the existing certificate (.p12 and its password) in Codemagic under Settings > Code signing identities > iOS certificates, reference name `pta_distribution`. Then under iOS provisioning profiles use Fetch to bring in the 4 profiles (Prayer Times Asia, Widgets, Watch, Watch Widgets).
