# Attunetion App Store release audit

Track remaining work in the [shared project task list](../TASKS.md).

**December 8, 2026 · visionOS 1.0.1 (18) · Waiting for Review.** Apple accepted the replacement in the same review case at 07:40 CET. The version uses manual release. On December 7, App Review rejected build 16 under guideline 2.3.8. The store listed the app as Attunetion, while the installed app displayed Intentions. The replacement build uses Attunetion as the visionOS display name with the same bundle identifier. [App Review case](https://appstoreconnect.apple.com/apps/6757886472/distribution/reviewsubmissions/details/3371ebb6-ad6d-435d-adc9-ae5e50b8acfc).

Build 18 uses the build 16 app and widget sources with a visionOS-only project change for the display name and build number. Xcode verified the signed archive and Apple acknowledged the upload at 07:37 CET. The simulator registered build 18 as Attunetion. Seven selected visionOS checks passed, covering manual writing, garden controls, navigation to and from the room reminder, and intention selection. The source patches, archive, logs and test results are under `~/Documents/Attunetion Release/1.0.1-18/visionOS/`.

**December 5, 2026 · macOS 1.0.1 (17) · Waiting for Review.** Apple accepted the single-item macOS submission at 10:57 CET. The version uses manual release. App Store Connect confirmed build 17, the English (U.S.) listing with four screenshots, the review contact, published privacy disclosures, age ratings, Apple’s standard license, and availability in 174 storefronts with mainland China excluded. [App Review submission](https://appstoreconnect.apple.com/apps/6757886472/distribution/reviewsubmissions/details/98f9783a-8834-403b-99e2-454c79929947).

Build 17 adds the compact reminder, adaptive library, Stillwater focus view with optional lake audio, and direct access to personalized intentions. Xcode 27.2 archived the Apple silicon and Intel binaries from revision `6c57c2144cfc14e514a7ef13257cc1a6aad943ca` plus the saved release patch. The archive, exact source patch, upload log, and screenshot hashes are under `~/Documents/Attunetion Release/1.0.1-17/macOS/`.

All seven repository check suites passed. The Mac layouts, focus selection, and AI consent prompt were verified on desktop, and the production service returned personalized suggestions through the native client. The three new 1280 × 800 screenshots used fictional data in the shipping views and passed format, OCR, and independent visual review. The existing Mac screenshot follows the new three. Production cross-device sync and physical device checks remain open.

**December 5, 2026 · visionOS 1.0.1 (16) · Waiting for Review.** Apple accepted the single-item visionOS submission at 10:44 CET. The version uses manual release. App Store Connect confirmed build 16, three English (U.S.) screenshots, the motion disclosure, and availability in 174 storefronts with mainland China excluded. [App Review submission](https://appstoreconnect.apple.com/apps/6757886472/distribution/reviewsubmissions/details/3371ebb6-ad6d-435d-adc9-ae5e50b8acfc).

Build 16 includes the Stillwater home, immersive garden and guided minute, floating reminder, and native widget for visionOS 26 and later. The home wraps its header in narrow windows and displays long intentions in full. Xcode 27.2 archived and uploaded the app from an isolated copy of revision `6c57c2144cfc14e514a7ef13257cc1a6aad943ca` plus the saved release patch. Other in-progress workspace edits were excluded. The archive, source patch, upload log and test results are under `~/Documents/Attunetion Release/1.0.1-16/visionOS/`.

The visionOS 27.0 simulator passed all 14 selected checks across the main run and a rerun of the guide test with its scroll gesture scoped to the guide. On visionOS 26.4, four focus tests and the garden-to-reminder, return and persistence flow passed after restarting the test runner. All seven repository check suites passed. The archived app and widget contain 14 localizations each, with the Stillwater and widget tables verified against their sources. The three 3840 × 2160 store captures came from the submitted sources and passed a separate visual and copy review. Physical Vision Pro and production cross-device sync checks remain open.

**December 2, 2026 · iOS 1.0.1 (15) · Waiting for Review.** Apple accepted the iOS resubmission at 12:38 CET, and App Store Connect showed build 15 as the only submitted item. The version uses manual release. Source revision `afe98ca` is recorded locally, and the signed archive is in `~/Documents/Attunetion Release/1.0.1-15/iOS/`. [App Review submission](https://appstoreconnect.apple.com/apps/6757886472/distribution/reviewsubmissions/details/c5f49241-6a36-4c95-9260-1c410e39a7bc).

The native app and widget include 14 languages. App Store Connect has 13 listing localizations, and Filipino media is available locally because Apple does not offer a Filipino listing locale. The validated local media set in `appstore-marketing-runs/2026-12-02-112522-fpxk1sim/localized-media/` contains 140 screenshots or captioned variants and 42 marketing images. It covers a 6.9-inch iPhone, a 13-inch iPad, and both iPhone Duo displays in each app language. Localized iPad screenshots were verified across the whole listing. Selected iPhone and Duo placements were uploaded, including the corrected English Duo inner screenshot.

Seven repository check suites and the five iPhone and four iPhone Duo UI tests passed. A separate French detail test confirmed that the created date, theme, and font labels were localized in build 15. [Duo verification](IPHONE_DUO.md).

**December 2, 2026 · iOS 1.0.1 (14).** Xcode 27.1 archived and exported the iOS build with its widget and Watch companion. Apple acknowledged the upload at 11:53 CET, and TestFlight showed build 14 processing. The signed export SHA-256 is `f809c3355d46353a028e0529c9375a08f3d2029cb3751ea034dfeea5a7abb532`. The app and widget bundles each contain 14 localizations. [Duo layout and verification matrix](IPHONE_DUO.md).

Apple’s December 2 reply asked for the latest iOS build so review could resume. The existing App Store Connect draft showed build 11 selected and English (U.S.) as its only listing localization at preflight.

CloudKit Console confirmed that the production schema was deployed and read back all five SwiftData record types alongside Users. The promotion added only the five types and their indexes, with zero security-role changes. The record types have no public database grants. A production create, edit and delete round trip between signed-in devices still needs verification.

**November 27, 2026 · TestFlight 1.0.1 (13).** Xcode confirmed successful uploads and the start of Apple processing for iOS with its Watch companion, macOS and visionOS. This build adds the rounded, animated intention card. Tester availability still needs confirmation in App Store Connect.

**November 22, 2026 · 1.0.1 (11) · Hold submission.** Apple processed the three signed builds and each platform draft has build 11 selected. The iOS archive includes Watch and supports iPhone, iPhone Duo and iPad. The shared Apple ID is 6757886472. The nine answers were sent in the original App Review thread. Build 11 awaits Apple’s response before resubmission.

| Draft | Processed build ID | Signed export SHA-256 |
| --- | --- | --- |
| iOS | 2fc5405a-91bd-485d-9a3f-3275f29c7c11 | c670f6db7e4f00999fceb4d1da87001ecd82a81f5fc122972e47c1232321b3e4 |
| macOS | ea4f7388-4ad2-426e-a938-c1890bf4fc81 | 74dda08a8f3cc33b7f2f4adeb55c34d32874f80348bf76e07ca1fb5a6f245cb1 |
| visionOS | 83959f83-8521-4c47-9e40-c5d59be6ba70 | f454dd59900aa6f87f95f167037664930edb9fa9ac46762172030a4aed916202 |

The native commit is afdb3ed0b2048ca65cf2d3e6e93bf98436af7e1e. It updates the endpoint and build number from the platform-tested candidate below. Xcode showed automatic signing for the app, Watch and widget. Organizer uploaded iOS. Signed artifacts and screenshots are in `~/Documents/Attunetion Release/1.0.1-11/`. The 13-inch iPad passed onboarding, manual save and relaunch on build 11. The iPhone onboarding and relaunch test also passed in dark mode at maximum Dynamic Type. Device Hub showed the same saved intention after opening the Duo. Both Duo screenshot postures were accepted, alongside iPhone, Watch, Mac and Vision screenshots. The existing ten iPad screenshots were retained.

## November 26 TestFlight

Build 12 (1.0.1) uploaded successfully for iOS with its Watch companion, macOS and visionOS. The App Store drafts still use build 11. Commit cc112c142b63b1c3396ed169b2f8a21c7b7d1a53 adds focus packs on the monthly writing step, editable weekly and daily drafts, earlier access to consent-based personalized ideas, and an optional seasonal idea picker. The guide UI test passed on iPhone and 13-inch iPad, including the relationship pack across all three writing steps and selecting a seasonal intention. All three platform builds processed. Testing notes were saved for each. iOS build 12 lists Daily Intentions Testers as an internal group. The new external group Attunetion Beta has zero builds and zero testers pending external review contact information and the tester’s invitation address.

## November 22 review checklist

1. **Previous rejection.** Apple cited 4.3 and 4.2.6. Apple instructed the publisher to reply instead of resubmitting when disputing the finding. The [nine answers](APP_REVIEW_RESPONSE.md) were posted and verified in App Store Connect. Await the reviewer’s response.
2. **iCloud.** Xcode signed all participating apps for the shared container. CloudKit Console showed only Users in production. Initialized the five SwiftData types in development and previewed the additive deployment. Production schema approval and a successful create, edit and delete across two signed-in TestFlight devices remain outstanding. A signed development probe completed a private CloudKit round trip using two separate SQLite stores on the same Mac. The reader imported a synthetic intention and edited it. The writer imported that edit and deleted it. The reader confirmed the deletion on a subsequent launch. Continuous concurrent probes timed out and the first deletion check needed a later relaunch. Prompt delivery while both apps stay open, physical cross-platform behavior and production remain unverified.
3. **Storefront availability.** On November 26 App Store Connect confirmed mainland China is Not Available. Only mainland China was deselected. The updated questionnaire calculated 9+ in most storefronts. App Privacy was published with the app-specific device identifier, and all three platform listings use branded URLs.
4. **Device checks.** Physical notification delivery and tap, widget refresh and deep linking, VoiceOver, and distribution-build AI consent revocation and re-enable still need device evidence. Apple review and region-specific compliance remain open.

## Production service

All five AI features passed using synthetic data through the branded AWS host and regional API. Four focused operations use gpt-6-luna with no reasoning. Weekly generation uses gpt-6.2-sol at low reasoning. The credential comes from the website’s production configuration and is held server-side in AWS Secrets Manager. The website publishes the standard App Store license link, service terms, privacy and AI sharing disclosures. Manual entry requires no AI consent. See the [backend deployment record](../daily-intentions-backend/DEPLOYMENT_RECORD.json).

## Historical build 10 audit

The following was recorded before build 11. Its pending hosting, provider, and store-login items have since been resolved as described above.

**November 22, 2026 · Version 1.0.1 (10) · Hold submission.** The signed release candidate covers all six requested devices. The outstanding release gates are production iCloud round-trip testing, the production AI credential and model rollout, and completion of the authenticated App Store listing.

Use `Attunetion.xcodeproj`, scheme `Attunetion`, team `EJLR2RPSV2`, bundle `com.nathanfennel.Attunetion`, and Apple ID `6757886472`. The similarly named Daily Intentions project is legacy. Final native source revision is `f0e49c0ba2d0763e79a65f5dc2c98c93c124bcba`. The remote tag `attunetion-1.0.1-build10-candidate` identifies those sources. Later commits cover the website and release evidence. The release was built locally using Xcode 27.1. Archives, exports and test summaries are under `~/Documents/Attunetion Release/1.0.1-10/Reviewed/`.

## Platform coverage

| Device | Package | Observed flow |
| --- | --- | --- |
| iPhone 17 Pro | iOS IPA | Completed onboarding, deferred notifications, skipped first entry, reopened home, and verified manual save/relaunch. |
| iPhone Duo | Same iOS IPA | Dedicated Duo simulator completed onboarding, reopened home, and retained a manually entered intention after relaunch. Fold/unfold transitions remain untested. |
| iPad mini | Same iOS IPA | Completed onboarding, reopened home, created a manual intention and found it after relaunch. |
| Apple Watch Series 11 | Companion inside iOS IPA | Installed the packaged Watch app, completed compact onboarding by picking an intention, and found it after relaunch. |
| Mac | Native Mac App Store PKG | Launched to the intended direct-entry home, opened the editor, typed a draft, verified Save enabled and canceled. A separately identified sandbox copy of the archived executable saved a synthetic intention and displayed it after quit/relaunch. CloudKit was disabled for that isolated persistence check. |
| Apple Vision Pro | Native visionOS IPA | Completed onboarding, deferred notifications, created a manual intention and found it after relaunch. Physical headset interaction remains unverified. |

The iPhone and iPad tests used iOS/iPadOS 26.4.1, Duo used iOS 27.1, Watch used watchOS 26.4, and Vision used visionOS 27.0. These are simulator checks except for Mac. All seven repository check suites passed for consent, deletion, flows, migration, preferences, reminders and widget dates. All fifteen backend tests passed.

## Signed exports

| Relative file in Reviewed | SHA-256 |
| --- | --- |
| iOS/AppStore/Attunetion.ipa | f447b6ed3a72ecb967de1dafbbf612648b6f3f694ff2feccb26f3e292ff1ce17 |
| macOS/AppStore/Attunetion.pkg | ca9fe80f599be0552420e7318f3948e1bfcdd451728a057eb3bd33169a879be0 |
| visionOS/AppStore/Attunetion.ipa | ab6a2a26be7f2fee31d7c95e333e9b572786eadbde2b1a1cb2cc0094e23309b5 |

Apple server-side validation succeeded for all three archives using Xcode’s validation method. No build was submitted for review. Each platform directory also contains its signed archive. The iOS export includes the iOS widget and companion Watch app. All participating app binaries have the production CloudKit entitlement and the same container. The Mac App Sandbox permits outgoing connections.

## Changes affecting review

- Repaired the Watch bundle identity, installability and host packaging. Added a compact first-run choice using existing intentions. Fixed visionOS compilation and native layered app icon.
- Made onboarding scroll at compact sizes. Manual writing is available without an account or third-party AI permission. Retained the existing direct-to-home experience on Mac.
- Connected private CloudKit to the existing SwiftData store. Views observe record changes. AI sharing requires affirmative consent on the device making the request. Revocation blocks later requests and suppresses results from an in-flight request. The deletion confirmation and published policies explain propagation.
- Removed the externally supplied photo unlock key and automatic public curation. Production photo catalog routes returned 404. Empty catalog options are suppressed and bundled themes remain usable. Keep remote photo curation out of listing claims unless the service, content rights and required moderation are verified.
- Added device identifier disclosure to the privacy manifest and published updated terms, EULA, privacy/AI disclosures and support on the developer's subdomain. Check the App Store privacy questionnaire independently from the manifest. Verify the organization's OpenAI retention settings before making a more specific retention claim.
- The website repository now owns the subdomain deployment through `npm run deploy:attunetion`. Verified website revision `8ae6c88e4808271f51db7e134d1a119ca6ff2617`. The responsive marketing site selects the current Apple device family and defaults unknown visitors to iPhone. Store downloads are hidden while Apple's US lookup has no public record. Repeat the marketing deployment once that storefront is live (set STORE_COUNTRY for a different launch storefront).

## Before submission

1. **Production CloudKit.** Inspect and deploy the additive schema for `iCloud.com.nathanfennel.Attunetion` in CloudKit Console. A signed entitlement alone cannot establish the deployment state. Using approved test devices on the same iCloud account and a distribution build, create on iPhone, observe and edit on a second platform, and check the edit and deletion on both. Include Watch and Mac, restart, offline edits, duplicates after reconnect and independent per-device AI consent. The local fallback preserves offline usability but can conceal cloud initialization failures. CloudKit management access and a designated pair of signed-in test devices were unavailable.
2. **Production AI.** Five live routes answered synthetic theme, weekly, monthly, rephrasing and quote requests. The public API serves revision `afa1a117f415aa1a7e6522748ce74764d9765a96`. The new backend selects `gpt-6-luna` without reasoning for lighter tasks and `gpt-6.2-sol` at low reasoning for weekly generation. Both accepted direct synthetic requests using the app project's available provider credential. The website's sensitive production credential could not be verified as the same key. Bind the backend to the website's designated managed secret, deploy the reviewed backend revision, then repeat all five checks against the production hostname. Confirm the server enforces durable quotas with synthetic traffic. Keep secrets server-side.
3. **Hosting exception.** The existing native API is reachable. The new branded host serves the website. The AWS API preview still requires IAM, and API cutover, repeatability, abuse controls and rollback are unverified. Preserve working production during completion of the migration. See the deployment records under daily-intentions-backend.
4. **App Store Connect.** The browser stopped at Apple sign-in. Confirm the platform versions, build-number availability, agreements, tax/trader information where applicable, availability, export compliance, age questionnaire, privacy labels and review contact. Set the marketing, support and privacy URLs below. Record the license selection. If selecting a custom EULA, review Apple's minimum terms and enter the approved text and applicable territories in App Store Connect. Publishing a web page alone does not configure this field. Supply appropriate screenshots for each required device slot and review notes describing the no-account manual path, optional AI choice and Watch first run. Upload for processing, inspect warnings, select builds and verify the review submission state separately.
5. **Final device QA.** Exercise notifications with Allow and a real delivery/tap, iOS widget refresh and deep link, VoiceOver, large Dynamic Type, light/dark appearances, Duo posture changes, and revoke/re-enable AI on the signed candidate. Record screenshots and results. No public age rating should be advertised until Apple assigns the storefront rating.

## Information for the App Store Connect review

The candidate's privacy manifest declares device ID, product interaction, other user content, other diagnostics and coarse location as linked. Check each category and purpose against the deployed providers and optional photo requests, especially hosting diagnostics and IP-derived location. Confirm the answers account for third-party retention. The account holder must confirm the final questionnaire. The app has no required signup and its core manual flow works without AI permission. Enter the storefront age questionnaire for the actual enabled content and optional generated output.

Suggested private reviewer instructions: On iPhone, iPad or Apple Vision Pro, finish or skip onboarding, defer notifications, select New Intention, enter text and tap Save. Relaunch to see the entry. On Apple Watch, choose an example at first launch. On Mac, choose Create Intention from the empty state. AI features separately ask permission to send relevant text through the app service to OpenAI. To revoke, open Settings, Suggested Intentions, Stop Sharing with AI.

The website release is live. The change that makes its command available on the website's default branch is in [website pull request 98](https://github.com/fennelouski/nathanfennel.com/pull/98).

## Store URLs and primary references

- Marketing https://attunetion.nathanfennel.com/
- Support https://attunetion.nathanfennel.com/support.html
- Privacy and AI https://attunetion.nathanfennel.com/legal/privacy-policy.html
- Terms https://attunetion.nathanfennel.com/legal/terms-of-service.html
- EULA https://attunetion.nathanfennel.com/legal/eula.html
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) cover completeness, metadata, privacy, explicit permission to share with third-party AI and review access.
- [Apple submission requirements](https://developer.apple.com/news/upcoming-requirements/) and [license agreement setup](https://developer.apple.com/help/app-store-connect/manage-app-information/provide-a-custom-license-agreement/) govern the submission.
- [OpenAI model catalog](https://developers.openai.com/api/docs/models) and [Vercel sensitive variables](https://vercel.com/docs/environment-variables/sensitive-environment-variables) inform model choice and credential verification.
