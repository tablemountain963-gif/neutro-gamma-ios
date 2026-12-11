# Neutro Gamma

Native SwiftUI terminal for 0DTE gamma on iPhone (iOS 17+). It reads the existing dashboard at `https://neutro-gamma.vercel.app`. Tradier and ITMatrix keys stay on the server. The phone stores only the dashboard password, in the iOS Keychain.

The app is read-only. It never calls strategy swap, ingest, or failover.

## Sideload on Windows

You do not need a Mac. Download `NeutroGamma-unsigned.ipa` from the GitHub Actions artifact on this pull request, or from the Release created by a manual run of the **iOS unsigned build** workflow.

A free Apple ID signature lasts **7 days**. Install the same IPA again before it expires. AltStore can refresh the app while AltServer is running on the PC.

### AltStore

1. Install [AltServer](https://altstore.io) on Windows (Apple Devices / iTunes, plus iCloud).
2. Install AltStore on the iPhone from AltServer.
3. In AltStore, open My Apps, tap **+**, and choose `NeutroGamma-unsigned.ipa`.
4. Sign in with the Apple ID you use for sideloading.
5. On the iPhone: Settings → General → VPN & Device Management → trust the developer certificate.
6. Open **Neutro Gamma**.

### Sideloadly

1. Install [Sideloadly](https://sideloadly.io) on Windows.
2. Plug in the iPhone and trust the computer.
3. Drop `NeutroGamma-unsigned.ipa` onto Sideloadly, enter the Apple ID, and start the install.
4. Trust the certificate the same way as above.
5. Re-sign before the 7th day.

The bundle id is `com.skeleton.neutrogamma`. The IPA is unsigned on purpose (`CODE_SIGNING_ALLOWED=NO`). AltStore or Sideloadly signs it with your Apple ID.

## Log in

Demo mode is on the first launch, so the app opens with fixtures and no password.

For the live book:

1. Settings → **Sign in for live data**.
2. Enter the same password as the website.
3. The app `POST`s it to `/api/login`, keeps the `ng_session` cookie, and stores the password in the Keychain so a 401 can sign in again. The password is not written into the repo or into logs.

Turn Demo mode off to poll. Polling runs only while the app is in the foreground: every 2 seconds on Gamma Map and Live Map during the weekday dash window, and slower on the other tabs.

## Demo mode

Settings → Demo mode, then pick a tape:

- **Spec 722.45** is the labelled synthetic overlay. The spec’s “9:25:16 PM” clock is **21:15:16 ET**. This file is not that overnight capture; the real 21:15:16 payload is still on its way.
- **Dec 8 close** is the recorded 15:54 ET book, with history, bars, and the Gamma Map engine.
- **Overnight** is the synthetic overnight wrapper.

There is no IWM capture in the fixtures. QQQ uses its close tick.

## What the numbers mean

GEX is dollars of dealer hedging per $1 move. Calls are positive and puts are negative.

One **Flip** is shown. It is the ladder’s re-priced flip (strike GEX and one ATM IV) when the Gamma Map response matches this spot, otherwise the cumulative crossing. A second figure, when it is on screen, is labelled **Cumulative flip** (or **none**) or **Zero γ (chain)**.

Day change uses Tradier `prevClose` when the payload has it, otherwise the dashboard's own prior (the spec tape's 721.14, or `prior_close_ref`). ITM `prior_close_spot` from the state and live grid is not used. After hours the status pill reads **OVERNIGHT**. A strike that is both the king and the put wall shows one badge, **KING · PUT WALL · KF**. The spot row has no white box.

An overnight record that is missing `z` / `gamma_scope` has an empty strike list. The ladder says so instead of drawing a fake book.

Hero King only considers strikes inside ±4% of spot. Call and put walls use ±5%. Ceiling and Floor use ±3%.

## Build

`project.yml` is the XcodeGen spec. The workflow `.github/workflows/ios-build.yml` runs on `macos-15` for pull requests, manual dispatch, and `v*` tags. It does not run on every push. It runs the unit tests on a simulator, archives Release for `generic/platform=iOS` with signing off, and uploads `NeutroGamma-unsigned.ipa`. Dispatch and tags also attach that IPA to a prerelease.

```bash
xcodegen generate
xcodebuild test -project NeutroGamma.xcodeproj -scheme NeutroGamma -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
```
