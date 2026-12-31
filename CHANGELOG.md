# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]
### Added
- The e-mail with the verification code has a link that opens the app. On the phone that asked for the code, the app fills in the code and goes on with adding the e-mail address, also when it was closed in between. The code is only used for the address that was entered in the app. The app remembers that address until the code is used, for 24 hours at most. Typing in the code still works

### Changed
- Setting up the app starts with one screen in place of four: after the opening animation it shows the picture, one line about Yivi and the terms to accept. The pages about control and security, and the texts above the terms that said the same, are gone
- Setting up the app no longer asks for an e-mail address. The app registers as soon as the PIN is confirmed, and going back after a failed registration leads to choosing a PIN
- Reading the chip of a document takes about a second less: the app no longer waits before it starts to authenticate to the chip. This comes with the upgrade of vcmrtd to v5.4.1

### Fixed
- When a document is taken away during the NFC read on Android and the read fails, the app asks to put the phone back on the document. In some cases it showed only a general error, because the reader did not recognise what Android reports as a lost document

### Security
- When it asks for an SMS code, the app proves to the SMS issuer that the request comes from the real Yivi app on a real device: with hardware key attestation on Android, also in the F-Droid app, and with App Attest on iOS. The issuer uses this to stop scripts from having SMS messages sent. A device that cannot prove it, or not within ten seconds, asks for its code without the proof ([#667](https://github.com/privacybydesign/irmamobile/issues/667))

## [8.6.1] - 2026-12-23
### Changed
- When setting up the app fails because the phone has no internet, the app says so and asks to turn on Wi-Fi or mobile data. It used to say only that something went wrong. "Try again" goes on with the PIN and e-mail address that were entered, and the question "Why do I need internet?" opens an explanation.

### Fixed
- The MRZ scanner no longer repairs a document number that does not match its check digit. Since 8.3.2 it swapped one look-alike character (0/O, 0/D, 0/Q, 1/I, 2/Z, 5/S, 8/B) until the check digit fitted. That used the check digit up, so a number misread in another way could come out as a different number that passes every check, and the chip then refused the key derived from it. Such a frame is thrown away again, as before 8.3.2, and the scan goes on until the number is read as printed. One case is kept, by a rule that does not use the check digit: an O in the number of a Dutch passport or ID card that expires before 1 December 2029 is read as a 0, because the letter O does not occur in those numbers and the camera reads the 0 as an O in many frames. A Dutch document that expires later has no 0 either, so an O read in its number stays a misread. That rule is in the MRZ parser, which the app upgrades for it. The parser's own repair of a passport number, which is older than 8.3.2, is gone with the upgrade: it swapped every O and 0 until the check digit fitted. A reading is still only accepted once two camera frames agree
- When the chip of a document refuses the key derived from the scanned or entered data, the NFC screen says that the details do not match the chip and offers "Go back", to the scanner or the manual entry, instead of "Try again" with the same data. The reader also stops at the first refusal, where it offered the chip the same key five times: a chip counts refusals and may answer slower after each. This comes with the upgrade of vcmrtd to v5.4.0 This needs the vcmrtd release that reports a refused key as `DocumentReadingError.accessKeyRejected`
- The camera reads the MRZ of a passport that has no personal number in it, such as a Dutch passport issued since August 2021. Both lines of such a passport hold a run of 15 or more `<`. ML Kit broke each line off in that run and returned the end of the line, with its check digit, as a separate piece of text, so the app found no MRZ and the scan never finished unless the passport was held very close. The app now puts the pieces of a line back together by their place in the frame: the MRZ is printed in a fixed pitch, so the width of what was skipped tells how many `<` it held. No letter or digit is added or changed, and the check digits still decide whether the lines are accepted.
- The end of an information sheet, such as the one about sharing error messages, was hidden under the navigation buttons of an Android phone that shows them. What a sheet shows now ends above them.
- While an ID card or a residence permit was read, the NFC screen could swap the running read for one that had not started. The reader is kept per scanned document, and two readings of the same card never counted as equal, so the screen got a new reader whenever it was built again with the same details. Passports and driving licences were not affected

### Security
- Update four Ruby gems that Fastlane and CocoaPods use to build the app: addressable to 2.10.0, activesupport to 7.2.4, concurrent-ruby to 1.3.8 and faraday to 1.10.6. This solves 25 of the 28 open security alerts for the gems. They are only used to build the app and are not part of it

### Internal
- The jobs of the CI and delivery pipelines moved to the shared repository [github-workflows](https://github.com/privacybydesign/github-workflows), so a pipeline is changed in one place for every repository. The secrets, the environments and the versions of Flutter, Go and Xcode stay in this repository. The actions move to their current major versions with it; the old ones still targeted Node.js 20, which GitHub no longer supports
- Two more causes of failing CI runs are gone. The SBOM job of the delivery workflow uses the Gradle cache of the app builds, where it still downloaded everything from Maven Central. Updating the schemes before a build no longer fails when a scheme changes while CI checks it out
- Release builds are uploaded to TestFlight (internal testers) and to the internal track of Google Play by the delivery workflow, when a merge to `master` raises the build number. Moving a build further stays a manual step in App Store Connect and the Play Console. The new "Distribution dry run" workflow, started by hand, has both stores validate a release build without uploading it
- The release builds of the delivery workflow only start when the build number in `pubspec.yaml` goes up, no longer on any change to the version line: the stores refuse a build number they have already seen
- What a user writes in the feedback box of the review prompt arrives under User Feedback in Sentry, one item per message. It was sent as a plain message, which put it between the errors under Issues and, since 8.5.1, all in one issue ([#874](https://github.com/privacybydesign/irmamobile/issues/874))

## [8.6.0] - 2026-12-15
### Changed
- Upgrade irmago to v1.7.2. A credential signed with an issuer key that a scheme update gave the expiry date -1 is treated as revoked and no longer used in sessions, and the app reads its credentials again after every IRMA scheme update. gabi moves along with it and rejects malformed zero-knowledge proofs ([GHSA-9j2f-qcm7-fw2g](https://github.com/privacybydesign/gabi/security/advisories/GHSA-9j2f-qcm7-fw2g))
- A new flow for adding a passport, ID card, residence permit or driving licence ([#748](https://github.com/privacybydesign/irmamobile/issues/748)). Tapping the document in the list of data to add opens the camera straight away, without the page about the data first, or manual entry in a build without text recognition. The frame on the camera shows where the document and its lines go, Back and Cancel on the camera return to the list, and reobtaining a document also goes straight to the camera. Reading the chip keeps one layout from start to end: put the phone on the document, a ring with the progress while it is read, and a check when it is done, without texts that change while reading. On Android the reading starts as soon as the screen opens; on iOS one tap on Start opens Apple's NFC sheet, which shows the same text and the progress. With NFC turned off, also when it is switched off during the read, Android offers to open the NFC settings and carries on once NFC is on. The face check intro shows a still picture and one button, and the screen that adds the document shows only the document's card
- Age attributes (`over12`, `over18` and so on) are one row on a credential card, such as "Age: Older than 21, not older than 65". "Show all ages" shows a pill for every age. A card that compares the data with what an organisation asks for keeps a row per age
- The Dutch texts of the document screens say "je" instead of "u", and the NFC screen titles all start with "Lees", such as "Lees identiteitskaart"
- Upgrade vcmrtd to v5.2.0: the progress of reading the chip moves along while the photo is read, instead of standing still and then jumping. A chip that is lost during a read is reported as such, so the app can ask to put the phone back, and the reader leaves its NFC-off state once NFC is switched on again
- On iOS a reading survives the chip dropping out, which happens often while the photo is read. When iOS ends the NFC session, the screen keeps the progress and offers to carry on with "Continue reading"; while iOS keeps NFC to itself after that, it shows "Waiting for NFC…" and tries again in the background. Apple's NFC sheet asks the same on every attempt. Upgrades vcmrtd to v5.3.0 with its iOS session recovery ([vcmrtd#268](https://github.com/privacybydesign/vcmrtd/pull/268)) and flutter_nfc_kit to yivi-3.7.0-1
- Upgrade irmago to v1.7.0, which tells the app which credential types are no longer issued. The other Go modules move with it, among them `golang.org/x/crypto` 0.57.0 to 0.59.0 and `github.com/bwesterb/go-atum` 1.1.6 to 1.1.7

### Fixed
- When the connection with the chip dropped while reading a document, an ID card in particular, the app showed a red and grey error screen instead of the reading: it did not know vcmrtd's reconnecting state. Now the progress stays where it was, the screen says it looks for the document again and asks to put the phone back, and the reading carries on. A reading that fails after losing the chip asks the same, with a retry. A reader state the app does not know shows the reading screen instead of an error
- Data the scheme no longer issues (a past `DeprecatedSince` on the credential type or its issuer, such as iDIN's "Bank data" and "Age") no longer offers "Reobtain", which sent users to an issuer that is gone. irmago now marks such data as deprecated and sends no issue URL for it, and leaves it out of Add data and of what a disclosure offers to obtain, also for OpenID4VP requests. When the data is about to expire, has expired or is revoked, its card says it is no longer issued and cannot be renewed, and points to Add data ([#602](https://github.com/privacybydesign/irmamobile/issues/602))
- A disclosure that asks for data the user neither holds nor can obtain, for instance because it is no longer issued, no longer leaves the app on a loading spinner that cannot be closed. It says the request cannot be completed because the organisation asks for data that cannot be obtained; closing it cancels the session ([#844](https://github.com/privacybydesign/irmamobile/issues/844))
- On some Android phones the QR scanner showed "Scanning is not supported on this device. No cameras available." instead of the camera. The app asked for a lens with a standard focal length, which is only needed on iOS, and since 8.3.0 the scanner no longer falls back to the default camera when a phone does not report such a lens. On Android the app now always uses the default back camera. When the camera cannot be started for another reason, the scanner says so in the user's language

### Security
- Upgrade Go to 1.27.5 (the go directive in `yivi_core/go.mod` and the build environment action). It fixes GO-2026-7049, GO-2026-7051 and GO-2026-7052 in `net/http` and GO-2026-7038 in `encoding/json`, which the Go bridge reaches through irmago, so govulncheck flagged them

### Internal
- A build stops with an explanation when the scheme submodules in `irma_configuration/` are not checked out, as after `git clone` without `--recursive` or `git worktree add`. Such an app built fine but could not start ("expected default keyshare scheme pbdf could not be found in configuration"). `pod install` runs the new `check_irma_configuration.sh`, and the Android build checks the same in Gradle when it merges the assets, along with the link of the schemes into the assets. `bind_go.sh` only warns, because the Go bridge builds without the schemes (CI does so), and the JVM unit tests do not need them either. `just get` checks the submodules out
- CI depends less on servers that refuse or drop a download. Gradle and the Android dependencies are cached, where every job downloaded them again and Maven Central answered with a 429. The cache of the Go modules works again: it looked for `go.sum` in the wrong directory. Building the Go bridge and installing SQLCipher are tried again after a network error, and only the jobs that need SQLCipher install it. The Android SDK components that Gradle installed during every build are part of the cached SDK. One failed Android build no longer cancels the others, and pull requests of Dependabot skip the changelog check
- The status checks of Dependabot's pull requests build the iOS app without signing it. Dependabot's runs do not get the Actions secrets, and its own copy of the Apple development secrets dates from July 2023, so the iOS build of every Dependabot pull request failed. The `APPLE_DEVELOPMENT_*` secrets are no longer needed in the Dependabot context
- A newly published Go vulnerability no longer fails the checks of pull requests that do not change Go code. It is a warning there, and still fails the runs on `master`, including the weekly one
- Upgrade to Xcode 27.1 on CI, on the `xcode-27` runner image (macOS 27), so the iOS app is built with the iOS 27 SDK. App Review reported the iOS 26.1 SDK of 8.6.0 as outdated

## [8.5.1] - 2026-11-30
### Changed
- "Need help?" no longer shows an organisation's web address below its name, in the recent and search lists and on the contact page: some requestors have addresses that only confuse. The contact page still shows the organisation's support email. The bar of the help pages says "Help" instead of repeating the "Need help?" question above each page's own question

## [8.5.0] - 2026-11-24
### Added
- Residence permits as their own document. A residence permit is read with the ID-card screens, but issued as the `residencepermit` credential through the passport issuer (vcmrtd v5.0.0). After reading the chip, the app checks that the card is the one picked: an ID card belongs to a national of the issuing state, a residence permit does not. On a mismatch it asks the user to go back and pick the other card, so a residence permit is never added as an ID card or the other way round
- A confirmation that the wallet was removed and its data deleted, shown on the enrollment screen after the app is reset from Settings, the forgot PIN screen or the blocked screen ([#801](https://github.com/privacybydesign/irmamobile/issues/801))
- Support for French language ([#806](https://github.com/privacybydesign/irmamobile/issues/806))
- "Need help?" as the one way into support, from the More tab, an activity and a session error. The user picks their problem and first gets a short answer, with a link where one solves it (MyYivi for a lost phone). Only when that doesn't help are they put through: to the organisation for its own requests, outcomes and data, using the website and email from the scheme or the requestor's hostname, and to Yivi support for the app and the data Yivi issues. When adding data fails, the user says whether they get it from Yivi or from another organisation. The mail to Yivi support names the problem and includes the app version, the device and, after an error, the error report. For a problem with an organisation, the user picks it from their recent sessions and activity, or searches every organisation in the scheme. Once there is an organisation to contact, its email or website is the one way forward: with an email address the app opens a mail to the organisation that names the problem and the error code, without the error report. A website that is only derived from a hostname can be the wrong one, so then Yivi support stays within reach. Recent sessions include ones the user never finished, such as a scanned QR code they cancelled, or left at the pairing code before the app knew the organisation: those are named after the server in the QR code. The app keeps them in memory only, until it restarts
- "Need help?" uses the support address and support page an organisation states for its end users in the requestor scheme (`support_email` and `support_url`). They come before the contact details of the issuer a requestor is paired with, which are not always meant for end users, and before the website derived from the requestor's hostname. A support page from the scheme is not a guessed website, so the way to Yivi support is not shown next to it. The organisation has the same support address when the user gets there from data it issued. The fields reach the app from irmago v1.6.1 on
- A link to the privacy policy on the terms screen of the enrollment, so it can be read before any data is processed
- The moment the terms were accepted is stored next to the version that was accepted

### Changed
- Session error screens say who caused the error when the error shows it: Yivi (keyshare, scheme, cryptography) or the organisation (`NEXT_SESSION`, `https`, `requiredAttributeMissing`). Errors that could come from either side never send the user to the organisation: Yivi support looks first. "Need help?" replaces "Send this message to Yivi" as the button. Sending the error report without asking for help is a link below the technical details, also for errors the organisation caused; a help request that ends at Yivi support sends it too, once per error
- The More tab has one "Need help?" tile under App management in place of "Frequently asked questions" and "Contact us"
- The dialog that confirms deleting all data from Settings now says that the activity history is deleted too, and that this cannot be undone: the deleted data cannot be recovered

### Removed
- The FAQ screen. "Need help?" answers its questions about logging in and a lost or new phone, and the background about Yivi is on yivi.app, linked from "About Yivi" in the More tab
- The Android app no longer asks for permissions it does not use. Dropped from both flavours: `RECORD_AUDIO` and `WRITE_EXTERNAL_STORAGE`/`READ_EXTERNAL_STORAGE`, which the camera plugin adds for video recording, and `WAKE_LOCK`. The F-Droid app also drops `VIBRATE`; the Play app keeps it, because the face verification SDK declares it

### Fixed
- Adding a certificate of conduct (VOG) from within the app opens the issuer's page in the external browser. In the in-app browser the page was lost after the identity check, so the VOG was never added; on Android the app then left the screen, which looked like a crash
- An OpenID4VP request whose DCQL `credential_sets` option names several credential queries, such as `"options": [["pid", "enrolment"]]`, is no longer refused with "not supported at the moment": such an option asks for those credentials together (irmago v1.6.1)

### Security
- Yivi only works on a device with a screen lock (a PIN, pattern, password or passcode, which fingerprint, face unlock, Face ID and Touch ID also use). On a device without one, a screen explains how to set it, both before enrollment and for existing users; on Android it opens the screen lock settings. The app checks again whenever it is reopened, so after setting a screen lock the user continues where they were
- Links in markdown texts, which can come from issuers (such as the FAQ in EUDI credential metadata), only open when they are `https` or `mailto` links. A link with another scheme, such as `javascript:`, `file:`, `intent:` or another app's custom scheme, is ignored
- An issuer or verifier logo or an attribute image in SVG format larger than 1 MiB is not drawn, so an oversized SVG cannot stall the app while it is parsed
- On Android, other apps can no longer draw over Yivi to capture or redirect taps, for example on the PIN keypad or a consent screen (tapjacking). From Android 12 on, their overlay windows are hidden while Yivi is in the foreground; on every version, a tap that arrives while another window covers Yivi is ignored
- An Android release build of the Yivi app no longer falls back to the debug key when no release key is given: the build fails instead. For local testing, debug signing can still be requested explicitly with `ORG_GRADLE_PROJECT_allowDebugSigning=true` (or `-PallowDebugSigning`). The F-Droid build is unchanged, because its build recipe builds without the release key
- On Android 12 and later, the app's data is no longer copied when the user moves to a new phone with Android's device-to-device transfer. `allowBackup="false"` only turned off cloud backup there; explicit data extraction rules now exclude all app data from both
- On iOS, third-party keyboards are no longer used in the app; the system keyboard is shown instead, so no keyboard extension sees what is typed. The fields for a document's number, dates and driving licence MRZ, from which the chip's access keys are derived, also turn off suggestions, autocorrect and keyboard learning (Gboard's incognito mode on Android), and the driving licence MRZ field no longer offers credit card autofill
- The NFC error details no longer copy sensitive data to the clipboard. With "show sensitive data" ticked, the dialog shows the chip data and the MRZ-derived inputs for the chip's access keys, but the copy button is off, as sending to Yivi already was; without it, the button copies the logs without personal data, as before
- Yivi looks at the environment it runs in, in release builds, when it starts, whenever it is reopened and every 30 seconds while it is open. These are checks on the device itself, which someone in control of the device can get around; they do not replace attestation of the app and the device by a backend
  - With a debugger attached, or a dynamic instrumentation tool such as Frida loaded into the app, Yivi shows a screen that says so and stays closed until it is restarted
  - On an emulator, inside an app-cloning container, or on a device with a hooking framework (Xposed, LSPosed, a tweak injector), the user gets the warning that a rooted or jailbroken device already gave, with its own explanation, and continues after accepting the risk
- On iOS, Yivi covers itself while the screen is recorded, mirrored or shared over AirPlay. iOS cannot keep an app out of a recording the way Android does, so the app hides its content for as long as the capture lasts. A new setting, "Allow screen recording", switches this off, like "Enable screenshots" does on Android
- On Android, the window is kept out of screenshots, recordings and the recents view from the moment it is created, instead of only after the app has started and read the user's preference
- On Android 14 and later, the content of the app is only given to accessibility services that are an accessibility tool, such as TalkBack, Voice Access and Switch Access. This already followed from the tapjacking protection; it is now set explicitly
- Yivi locks after five minutes without use while it is open, in addition to the existing lock after five minutes in the background. A touch, a key press and an action of a screen reader or another assistive technology all count as use
- Error reporting (Sentry) is only started once the user opts in. Before, it was started without the opt-in with crash handling off, and then reported uncaught framework errors by itself. A report the user sends from an error screen still goes out without the opt-in, and only that report. No default personal data is attached to reports
- The e-mail address and the phone number are no longer written to the device log when they are sent to the e-mail and SMS issuer, and the remaining log lines of the MRZ scanner and the iOS bridge are only written in debug builds
- A return URL that a requestor gives a session is not opened when its scheme is `javascript`, `vbscript`, `data`, `blob`, `about`, `file`, `content`, `intent` or `android-app`. Web links, phone numbers and other apps' own schemes still work
- The in-app browser only opens `https` pages, on Android enforced in the native code too. A cleartext `http` return URL with `inapp` opens in the user's own browser instead
- A deep link is passed to the app as properly encoded JSON. It used to be pasted into a JSON string, so a link with a quote in it could add fields to the event or break it
- The Android apps state their network security configuration: no cleartext traffic, and only the certificate authorities that ship with Android. That covers the Android network stack; Dart has its own, so the app also refuses every connection from Dart that is not `https`, on both platforms
- The TLS configuration of the Go bridge (the embedded root certificates and only AEAD cipher suites for TLS 1.2) also applies to the OpenID4VCI, OpenID4VP, status list and did:web traffic. Before, it only reached the IRMA and keyshare traffic
- In the F-Droid app, the face capture WebView only navigates to `https` pages on the host of the capture page, and cannot read files or content providers
- The storage key on Android is generated with the default `SecureRandom` instead of `getInstanceStrong()`, which is the same generator there but can block on some devices
- From irmago v1.6.1, the wallet only encrypts OpenID4VP responses and OpenID4VCI credential requests with JWE algorithms on an allow-list (no `RSA1_5`, `RSA-OAEP` with SHA-1, symmetric or password-based algorithms), and an encrypted credential request uses the content encryption algorithm the issuer supports. The OpenID4VCI authorization code flow always uses PKCE with `S256`. The EUDI database pins its SQLCipher parameters (`cipher_compatibility = 4`, the SQLCipher 4 defaults, so existing databases open unchanged) and is not opened with plain SQLite or SQLCipher 3

### Internal
- The Android builds in Status checks and Delivery first remove the runner's preinstalled Android SDK, .NET, GHC, Boost and Docker images, because they ran out of disk space. Our own Android SDK lives in `~/android-sdk`
- The Delivery, Changelog and iOS test recording workflows and the build environment action pin their third-party actions to a commit SHA (the versions they already used), and their checkouts no longer keep the GitHub token in the git config. Delivery runs with a read-only token
- `go fix` modernisations in the `structodart` developer tool, so the Go code passes the shared Go checks
- Status checks use the organisation's shared workflows next to our own Flutter/Fastlane jobs: Go checks with govulncheck for the Go bridge, dependency review, workflow lint and one `Status checks passed` gate. They also run on pushes to `master`, the merge queue and every Monday. Dependabot keeps the pinned actions and the Go modules up to date
- Dependabot also keeps the Dart/Flutter (pub) dependencies of `yivi_core`, `yivi_app` and `yivi_fdroid` and the Android Gradle dependencies up to date, grouped per ecosystem with the same 7-day cooldown. CocoaPods is left out: every pod comes from a Flutter plugin, so pub updates it
- Status checks run CodeQL (security-extended queries) on the Go bridge, the Android Java plugins and the workflow files, through the organisation's shared workflow. Dart is not supported by CodeQL, and Swift would need a macOS build
- The privacybydesign/pc-dart fork (pointycastle) is pinned to a commit instead of following `master`, in `yivi_core`, `yivi_app` and `yivi_fdroid`. The pin is the commit before the current `master`, which only added debug prints to `CMac.init`, so those prints are no longer in the app
- The Go bridge is built with `-trimpath` and without the Go symbol table and DWARF debug information (`-ldflags "-s -w"`). The Android library no longer contains the build machine's file paths (1,940 before, 2 after, from gomobile's own build info) and is 25% smaller (arm64: 45 MB to 34 MB uncompressed). Go stack traces are unaffected
- Enabled Private Vulnerability Reporting on repository and included SECURITY.md
- Release builds made with fastlane obfuscate the Dart code (`--obfuscate --split-debug-info`). The symbols needed to read a stack trace of such a build are kept as `dart-symbols-*.zip`, uploaded by Delivery as artifacts of their own, apart from the app artifacts. A stack trace is made readable with `flutter symbolize`; Sentry shows addresses until the symbols are uploaded there
- The names of the events that cross the bridge between Dart and Go are written out instead of taken from the Dart class names, which obfuscation changes. A test compares them with the events the Go bridge handles
- Upgrade irmago to v1.6.1, and Go to 1.27.4, which irmago declares (the go directive in `yivi_core/go.mod` and the build environment action). The other Go modules move with it, among them `lestrrat-go/jwx/v4` 4.4.0 to 4.6.0 and `golang.org/x/crypto` 0.55.0 to 0.57.0
- The Android release build states `minifyEnabled` and `shrinkResources` (R8), which were the Flutter defaults
- `ci_scripts/check_security_config.sh`, run in Status checks, fails when a security setting is undone: backup and cleartext rules in the manifests, certificate validation overrides, run-time code loading, a debuggable manifest, the obfuscation and Go build flags
- Every delivery build generates a CycloneDX SBOM of the Play Store and App Store app (`yivi-app.cdx.json` in the alpha and beta app bundles), listing the Dart, Go, CocoaPods and Android dependencies with their licences; `just sbom` generates it locally

## [8.4.0] - 2026-11-03
### Added
- Support for SD-JWT-secured W3C VCDM credentials (format `vc+sd-jwt`)
- An attribute image in SVG format is shown. It used to render blank, because every attribute image was drawn as a bitmap. Attribute images now draw like logos: as an SVG when irmago's new `mime_type` says so or, without one, when the image starts like an SVG; as a bitmap otherwise ([privacybydesign/irmago#779](https://github.com/privacybydesign/irmago/issues/779))

### Changed
- An attribute the issuer gave no display name is labelled with its key made readable, e.g. `targetCode` as "Target code" and `institutionBRINCode` as "Institution BRIN code", instead of the raw key ([#790](https://github.com/privacybydesign/irmamobile/issues/790))

### Fixed
- A credential, issuer or verifier logo that is not valid base64, or not an image, no longer shows as a grey error box: it is left out, as attribute images already were.
- Nested claims the issuer gave no display name keep their structure on the card ([#790](https://github.com/privacybydesign/irmamobile/issues/790))
  - The entries of a list are titled after the list and numbered per list, e.g. "ALIGNMENT 1/2" and "ALIGNMENT 2/2", instead of "ITEM 1/4" .. "ITEM 4/4" numbered across every such list on the card. A list of values inside such an entry is shown in that entry.
  - The fields of an object are shown under a heading with its key, e.g. "ACHIEVEMENT", instead of spilling into the level above, where they mixed with the fields of the parent and of other objects.
  - Each level shows its values first, then its nested objects and lists, then its images. A value used to land between two headings when its key sorted between theirs, where it read as part of the heading above it.
  - A first key that every attribute on the card shares, such as a VCDM credential's `credentialSubject`, gets no heading of its own. Neither does an mdoc namespace, however many the card shows: an mDL with AAMVA fields shows its elements in one list, as before. This needs irmago to send the format of a credential the wallet does not hold yet, which it does from v1.5.0, the version that adds `format` to credential descriptors.
- A screen reader now announces the search and add data buttons in the top bar of the data tab as "Search your data" and "Obtain data" ("Zoek in je gegevens" and "Haal gegevens op" in Dutch), instead of only "button" ([#726](https://github.com/privacybydesign/irmamobile/issues/726))
- A screen reader can now read the App ID and the version on the More tab, and activate the item that enables developer mode ([#727](https://github.com/privacybydesign/irmamobile/issues/727))
- A screen reader no longer announces the progress bar on the collect data screen by its numeric value; the "Step 1 of 2" text stays ([#728](https://github.com/privacybydesign/irmamobile/issues/728))

### Internal
- Add widget tests asserting the semantics of the data tab top bar buttons, the version button and the session progress indicator
- Add integration tests for issuing and disclosing `vc+sd-jwt` and Open Badges credentials against the Veramo test issuer and verifier on staging (`integration_test/vcdm_test.dart`)
- The debug log leaves out the images of attribute values (`base64_image`), as it already did for logos
- Upgrade irmago to v1.5.0

## [8.3.3] - 2026-10-16
### Added
- Amounts in attributes that use irmago's `currency:<code>` display hint (e.g. `displayHint="currency:EUR"`) are shown as currency in the app's language, e.g. "€ 12,50" in Dutch and "€12.50" in English. With an irmago that doesn't send display hints yet, or with an amount or code that can't be formatted, the raw value is shown as before ([privacybydesign/irmago#752](https://github.com/privacybydesign/irmago/issues/752))

### Internal
- Upgrade irmago to v1.4.2

## [8.3.2] - 2026-10-14
### Added
- The F-Droid face check covers the screen with an animated prompt to hold the phone upright while the phone is turned sideways or upside down, where the camera cannot find a face and the check would never complete
- On Android the MRZ scanner tells the user to tilt the document when a reflection washes out part of the MRZ: "Reflection on the document. Tilt it slightly." It shows once two of the last three frames had a reflection on the MRZ and goes away after three frames without
- The categories on a driving licence credential (`pbdf.pbdf.drivinglicence`, and its `pbdf-staging` counterpart) are shown as one table laid out like the back of the licence card, instead of three separate rows per category: a vehicle pictogram and the category code, followed by the issue and expiry dates, with "-" for a category that is not held. On the credential detail screen the table starts collapsed to the categories held and ends in a "+ 14 categories not held" row that expands the rest in place. On a disclosure, in the session and in the activity log, it shows exactly the categories being shared, with only the date columns that were requested, or a Status column (Held / Not held) when no date was requested

### Changed
- The face check in the Play Store and App Store builds also works with the phone held sideways, for people who can only hold their phone that way

### Fixed
- A credential with more than 32 attributes keeps the order the scheme gives them. Moving its photo to the bottom of the card used to shuffle the other attributes, which put Over 18 at the top of a driving licence with categories
- Tilting the phone to landscape during the face check in the F-Droid build no longer ends the issuance with an error (`LANDSCAPE_MODE_RESTRICTED`); the face check screen stays in portrait
- The F-Droid build finds the MRZ of a document on a textured surface such as a tablecloth, where it used to read the fabric below the document instead; it reads documents held at any angle, upside down included, and no longer stalls for seconds on frames without a document in them
- An MRZ line that OCR read a filler or two too short or too long is no longer thrown away; the run of fillers is brought back to length, which puts the check digits back in place
- The Play Store build picks the MRZ lines out of the text ML Kit reads by their upper case content instead of their length. Any other line on the document that happened to be 30, 36 or 44 characters long used to be mixed in, and the frame was then thrown away
- An MRZ reading is only accepted once two camera frames agree on the document number, birth date and expiry date. A single check digit lets about one in ten misreads of its field through, which used to surface later as a chip that would not open. A document number with one misread character (2/Z, 0/O, 0/D, 0/Q, 1/I, 5/S, 8/B) is corrected when its check digit settles which one: a single swap fits, or a single fitting swap turns a letter back into a digit, the direction OCR gets wrong far more often
- The MRZ camera runs at 1080p instead of 720p, which gives the OCR more pixels per character
- A camera frame that arrived after the MRZ scanner had released the camera no longer raises an unhandled exception
- The credentials in the add data screen keep a fixed order: the personal section first, then the other categories alphabetically, each sorted by name. irmago hands them over in a different order on every start. Credentials from the staging scheme (`pbdf-staging`) and the demo scheme (`irma-demo`) are listed separately at the bottom, under "Staging (test environment)" and "Demo (example data)"

### Internal
- The demo driving licence (`irma-demo.pbdf.drivinglicence`, "Dutch Driving Licence (demo)") gets the categories table too, and the bundled `irma-demo` scheme is updated to the version that adds it
- Integration tests for the driving licence categories table in `integration_test/driving_licence_card_test.dart`, against the demo driving licence: the issuance screen, collapsing and expanding on the detail screen, a licence with no category, every category or no category data at all, the Status and date columns on a disclosure, and the activity log entry of that disclosure. `issueCredentials` and `evaluateCredentialCard` skip the texts inside an attribute group when they read a card's attribute rows
- Attribute groups: a credential type can register a renderer (in `attribute_group_registry.dart`) that takes a set of its attributes out of the ordinary attribute rows and draws them as one widget, placed at the top, after a given attribute, at the bottom, or below the images. A renderer is handed only the attributes being shown, so on a disclosure it draws just what is shared, and it does its own comparison colouring
- Widget tests load the locale files through a `TestTranslationLoader` that decodes them on the test isolate. The locale files are now past the 50 KB at which `rootBundle.loadString` decodes on a background isolate, which never completes under the widget tester's fake async
- A pull request now has to update this changelog or carry the `skip-changelog` label, which a CI check enforces
- Upgrade the Regula face SDK: `flutter_face_api` to 8.4.1655 and `flutter_face_core_basic` to 8.4.761
- The `unit_test` CI lane also runs the tests in `yivi_app` and `yivi_fdroid`, which it used to skip

## [8.3.1] - 2026-10-05
### Fixed
- An image attribute whose value is not a decodable image, such as the single space some issuers send for an empty photo, now shows an empty value under its label instead of turning the credential card into a grey error box

### Internal
- Upgrade irmago to v1.4.1

## [8.3.0] - 2026-09-22
### Added
- Recognise the `mso_mdoc` credential format in event payloads, so that mdoc credentials from the Go client decode instead of throwing away the whole payload
- Decode the per-attribute `intent_to_retain` flag that mdoc verifiers send, so it is available to the app; it is not shown yet

### Internal
- Integration tests for mdoc issuance and disclosure against the staging EUDI stack (the EU reference Python issuer and Kotlin verifier): `integration_test/mdoc_issuance_test.dart` and `integration_test/mdoc_disclosure_sessions/`, sharing `helpers/eudi_stack_helpers.dart`. They cover the age-verification, PID and mDL document types end to end and assert what the user sees; see `docs/mdoc-integration-plan.md` for the list and the certificate prerequisites on staging
- Upgrade irmago to v1.4.0

## [8.2.1] - 2026-09-01
### Added
- Credentials the wallet has in storage but cannot render — an IRMA credential whose credential type is no longer in the scheme, or one whose display metadata the Go client could not read — are listed at the top of the Data tab in a warning card that states why, with a button to delete them. They were previously invisible: the storage they occupy could not be reached from the app, and a wallet that held nothing else reported itself as empty

### Fixed
- One unreadable stored credential no longer takes the Data tab down with it. The credentials the wallet can render and the ones it cannot arrive as a single snapshot, so the overview draws whatever did load; when reading the EUDI credentials fails, the IRMA credentials that did load are still delivered
- A credential whose display name the Go client cannot resolve, which happens when an issuer publishes OpenID4VCI credential display metadata the client cannot parse, now renders with the issuer's initial, or a neutral glyph, instead of failing an assertion in the avatar and blanking its card
- The Data tab shows a translated error message when its credential list cannot be loaded, instead of a raw Dart error string

### Internal
- Upgrade Flutter to 3.47.0
- Take the Material and Cupertino widgets from the standalone `material_ui` and `cupertino_ui` packages, which Flutter 3.47 split out of the SDK and deprecates there in November. Packages that still import the SDK copies keep the Yivi theme through a compatibility bridge around the app
- Install the arm64 Flutter SDK on Apple Silicon, so the macOS CI jobs no longer run the whole toolchain under Rosetta
- Render markdown with `flutter_markdown_plus` instead of `flutter_markdown`, which the Flutter team discontinued, and update `pinput` to 6.0.2
- Bump gomobile to v0.0.0-20260816165457-f98cc9b3c733, whose bind generator handles Go type aliases natively and so no longer needs the `gotypesalias=0` godebug workaround. The bindings it generates for the Go bridge are unchanged
- Install Go 1.27 in CI, the version `yivi_core/go.mod` asks for, so the jobs no longer download a second toolchain on top of the one they just installed
- Update the Go client to `irmago` v1.3.1, which declares Go 1.27 itself and so needs the Go directive in `yivi_core/go.mod` raised to 1.27 too. It brings did:key and did:jwk resolution in line with their method specs, accepts SD-JWT VC credentials that leave out the optional `iss` and `sub` claims, verifies Status List Tokens signed with a key published in the issuer's OAuth discovery metadata, decides `ES256K` support from the `jwx_es256k` build tag the bridge already passes rather than accepting the algorithm and failing later, narrows the developer-mode `did:web` fallback to plain HTTP to a 404 only, and reports the credentials it stored but could not load rather than dropping them from the list it returns. The generated bridge bindings are unchanged
- The compatibility bridge hands the translations the app root already resolved down to the widgets below it, rather than loading them a second time. Loading them twice left every screen under the bridge showing the previous language after a language switch, and blanked the app for an extra frame at startup
- Upgrade the Android Gradle Plugin to 9.3.1, Gradle to 9.7.0 and the JDK to 21, which AGP 9 requires. Contributors need a JDK 21 as well; see the README. This also drops a `:irmagobridge` entry that pointed at a directory the apps never had, which Gradle 9 rejects, and updates Mockito, whose byte-buddy could not read JDK 21 class files
- Compile against Android SDK 37, now that AGP 9 supports it, and update `permission_handler` to 13, which requires it
- Upgrade the remaining Dart dependencies, including ML Kit text recognition, the Regula Face SDK, `mobile_scanner`, `sentry_flutter`, `flutter_riverpod` and `go_router`. `flutter_bloc` stays on 7 while the app moves off it. The iOS `Podfile.lock` is regenerated; an existing checkout needs `flutter clean` before the first iOS build, because the ML Kit pods moved from Objective-C to Swift
- Read root and jailbreak status in `yivi_core` itself instead of through the `jailbreak_root_detection` package, of which the app used two calls out of eight. The checks it wrapped are kept: RootBeer plus the su and Magisk paths on Android, and the Cydia, suspicious-path and sandbox-write checks on iOS
- Pre-install every Android SDK component the build needs in CI, and pin the command line tools between the two revisions that can both see the platforms we ask for and write metadata the Android Gradle Plugin can read
- The Go bridge no longer forwards irmago's warnings to the app as errors. A warning is not an error, and hooking every one of them flooded the app, and the error reporting behind it, with non-fatal ones. Warnings arrive as debug log lines during client start-up; outside developer mode the log level drops to error afterwards, so later ones are dropped entirely. `irmagobridge/error_reporter.go` goes with the hook
- `SchemalessCredentialsEvent` carries a `problematic` list beside `credentials`, mirroring irmago's `clientmodels.ProblematicCredential`, and `IrmaRepository.getSchemalessCredentials()` yields the two as one record so they cannot drift apart. The new key is optional, so an event from an older Go client still parses
- Add tests for parsing the `problematic` key off the event when it is populated, empty and absent, and for the credential type card's initials fallback

## [8.2.0] - 2026-08-12
### Added
- Face verification for document (passport, ID card, driving licence) issuance: after reading the chip over NFC, the app runs a Regula liveness session and passes the resulting liveness transaction id to the passport issuer, which matches the live face against the chip portrait. The Play Store / App Store build uses Regula's native Face SDK; the F-Droid build runs Regula's web Face SDK in an embedded WebView that loads a Yivi-hosted capture page, so no proprietary native code ships in the APK. Whether the step runs is decided per session by the passport issuer (its face verification policy), which also names the Face API the liveness session targets — so face verification can be switched off remotely and no environment is pinned in the app.
- Show a confirmation message when you log out from the More tab, so the PIN screen that follows is not mistaken for part of logging out
- Certificates installed through the debug certificate management screen can now be deleted again from that screen
- Support for Token Status List revocation of SD-JWT credentials issued over OpenID4VCI

### Changed
- Credential and issuer text is resolved in the app language by the Go client instead of being picked in the app, and text the issuer did not translate falls back to English, or to a language it did supply, rather than reading "[translation missing]"
- Logos missing for the language you use are fetched in the background at startup and after a language switch, and appear once they arrive

### Fixed
- Credential logos supplied as SVG now render correctly instead of appearing blank
- The loading spinner is red on every screen; on some screens it was grey
- Finishing or dismissing a session while the app believes a session is still active underneath it no longer pops every screen off the navigation stack, which left the app unusable until it was restarted
- The Data tab no longer briefly reloads once an hour, nor every few tens of seconds while you hold a revoked credential: the wallet re-reads its credentials only when something about them actually changed
- A screen reader now reads out what the terms and conditions checkbox is for, instead of only that it is a checkbox and whether it is ticked; the link to the terms stays separately reachable next to it
- The same for the optional error reporting checkbox, and the sentence beside it is read as one phrase rather than broken into "Optional:", "Share error messages and app status" and "with Yivi"
- On the PIN screen, a screen reader announces the "Enter your PIN" heading and how many digits you have entered as separate items; the whole screen used to be a single item that fused the two and offered a pointless tap
- The screen that sends you back to your browser on iOS is read out as soon as it appears, so you are told what to do rather than being left on a silent screen, and the decorative arrow is no longer announced as an unnamed image
- Reading a driving licence now performs Active Authentication when the chip carries the licence's authentication key in DG13; it was previously only performed for documents that store that key in DG15, so it was never attempted for a licence
- On iOS the app is no longer covered by a full-screen blur while the NFC reader sheet is up, so the scanning animation and its progress text stay readable for the whole read. The biometric prompt is uncovered too, as it already was. While either is up the app switcher shows the screen underneath unblurred: the scanning animation, or whatever the prompt was raised over, which can be the unlocked wallet

### Internal
- The Go client schedules the credential status refresh again and wakes the app itself through the new `ClientHandler.CredentialsChanged`
- Carry an OpenID4VP request delivered through the W3C Digital Credentials API into the existing session flow, and report its ending back to the platform: the Authorization Response when there is one, and otherwise that the session was cancelled or failed
- Upgrade irmago so the Go client accepts those requests: it reads the request off `dc_api` on the session request instead of from a URL, and reports the Authorization Response on the session state
- Add the Android Digital Credentials provider: in the alpha build, register the credential types of the `pbdf` scheme with the Credential Manager as an OpenID4VP provider, and fulfil requests in a dedicated Activity that runs the ordinary session UI and hands the platform back the Authorization Response, a cancellation, or a failure
- Show a clear message when a disclosure asks for a credential the wallet does not have and cannot obtain, instead of a generic error
- Remove the unused RecentActivity widget
- Add an integration test for the required-update screen
- Add an integration test for switching the app language
- Add widget tests asserting the semantics of the two enrollment checkboxes, the PIN screen and the iOS back-to-browser screen, so the labels, roles and live regions screen readers rely on are covered
- Updated Git submodules
- Fix swallowed errors on cancelling embedded issuance flows
- The F-Droid build steps now live in `yivi_fdroid/fdroid_build.sh` with a test that runs them against stub tooling, instead of being inlined in the fdroiddata recipe once per release
- Upgrade the Android Kotlin Gradle plugin from 2.2.0 to 2.3.20, resolving the Flutter build warning that support for the old Kotlin version would soon be dropped
- Upgrade vcmrtd to v4.1.0: the BAC, PACE and secure-messaging MAC comparisons are constant-time, and the challenge/response and APDU hex dumps are behind the sensitive-data log gate rather than plain verbose logging
- The passport issuer's session URL is checked before the signed IRMA issuance request, which carries the attributes read off the chip, is posted to it: it must be https and on an explicit allowlist of IRMA server hosts
- The two flows that draw system UI in front of the app, the iOS NFC reader sheet and the OS biometric prompt, now suspend the privacy screen while they are up instead of switching it off and restoring it from the screenshot preference afterwards: suspensions are counted, are undone even when the flow throws, and leave that preference alone. Backgrounding the app blurs whatever the count says
- The iOS privacy-screen overlay can no longer stack or get stranded on screen: it is tracked by reference rather than looked up again by view tag through the deprecated `keyWindow`, adding it is idempotent, and removing it is no longer skipped when the privacy screen was switched off while the overlay was up
- Upgrade irmago to v1.3.0

## [8.1.2] - 2026-07-22
### Added
- Ask engaged users to rate Yivi after their fifth successful session; users who are not happy are offered a private feedback box instead of the app store (Play Store version only)
- Solve a proof-of-work challenge before requesting an SMS verification code in the embedded issuance flow, to make automated bulk requests expensive (no-op against issuers that do not hand out a challenge)

### Fixed
- Universal-link sessions are gated behind the PIN on a warm resume too, not only on cold start: when the app auto-locks after being idle and is then opened by a session link, biometric (Face ID / fingerprint) is withheld while a session is pending or in flight, so it can't unlock ahead of the incoming session
- Scanning a desktop QR code with the phone's camera app is again treated as a second-device session instead of running the same-device return flow
- On a second-device session, the relying party's client return URL is no longer opened in a browser on the phone (the browser session lives on the other device); the wallet confirms success locally instead. A `tel:` return URL still opens the phone dialer.
- You now get the option to obtain a new credential when you already have a suitable credential in disclosure requests with pre-defined values

### Internal
- Upgrade irmago to v1.2.0

## [8.1.1] - 2026-07-14
### Fixed
- Opening the app from a locked state via a universal link carrying a session no longer lets biometric unlock it: biometric is held back until the launch URL is known, so the session is deterministically gated behind the PIN (no unlock-then-relock flash)

### Internal
- Upgrade irmago to 1.1.1: Eudi database is now correctly encrypted

## [8.1.0] - 2026-06-26
### Changed
- Improved QR-code scanner on Android (both Play Store and F-Droid versions)
- Add biometrics support for app unlock (not for session authentication)
- Add support for hardware input for the pin
- Improved visual feedback when entering pin
- MRTD credentials are greyed out on devices that don't have NFC

### Fix
- Race condition in pin entering that caused double entry
- Glitch where "next" button would appear at the top of the pin screen
- Problem with Android system UI overlay colors

### Internal
- Upgrade Flutter to 3.44.4 and upgrade all dependencies
- Upgrade irmago to 1.1.0

## [8.0.0] - 2026-06-22
### Changed
- Make data tab, credential details, activity, notifications and add-data screens schema-independent
- Restructure session handling to use a schema-independent interface via irmago
- Add support for issuing SD-JWT VC credentials over the OpenID4VCI protocol
- Add support for pre-Authorized code flow with optional tx_code
- Add support for authorization code flow with `https://open.yivi.app/-/auth-callback` as the return url
- Extended support for OpenID4VP disclosures with DIDs
- Replace disclosure permission BLoC with Riverpod-based session state management
- Add certificate management in developer mode
- Redesigned credential card with support for nested claims
- Update the enrollment 'from' emailaddress
- Improved credential search algorithm
- QR code scanner is now a modal sheet

### Fixed
- Rooted device detection/acceptance flow now works correctly as the return url
- Bug that could cause session replay on Android

### Internal
- Integration tests are now run in parallel on CI

## [7.13.5] - 2026-04-22
### Changed
- Remove unsupported countries from sms issuance phone entry screen
- Add some missing country codes in sms issuance phone enter screen
- Automatically convert email input to lowercase in email issuance screen
- Update to vcmrtd v3.8.0 to fix German passport reading issues

## [7.13.4] - 2026-04-01
### Changed
- Add Tesseract4Android for F-Droid OCR 
- Add PACE CAM support

## [7.13.3] - 2026-03-09
### Changed
- For passports and ID-cards the app now also reads DG11 for names with diacritics and non-binary sex.

### Fix
- Bug in text input in email issuance screen allowed for leading and trailing whitespaces

## [7.13.2] - 2026-02-11
### Changed
- `smart_auth` is no longer a dependency of `yivi_core` and is not included in FDroid builds anymore
- Add support for German language
- Add pubhubs to list of issuers to open in external broswser

## [7.13.1] - 2026-01-22
### Fix
- Bug in passport reading that prevented passport with an MRZ that starts with PP from being read

## [7.13.0] - 2026-01-13
### Changed
- Add embedded issuance flows for email and mobilenumber
- Update icon on iOS to be compatible with the new iOS 26 icon theming system

### Fix
- Bug that caused PACE to malfunction on some Android devices

### Internal
- Upgrade to Xcode 26.1 on CI

## [7.12.1] - 2025-12-17
### Fix
- Bug where universal link was not handled properly on Android on cold start of the app

## [7.12.0] - 2025-12-15
### Changed
- Add support for reading out driving licences
- Add support for reading out ID-cards

### Fix
- Fix PACE bug for newer passport models
- Padding issues in disclosure screens
- Handle missing camera permissions in mrz scanner
- Missing assets in root detection screen

### Internal
- Add more details to missing pointer exception

## [7.11.2] - 2025-11-21
### Changed
- Add special FDroid target that doesn't rely on any libraries that aren't considered open
- Show error screen when passport issuer returns an error

### Internal
- Split Yivi up into multiple app project and a (shared) library project
- Use double quotes instead of single quotes everywhere in Flutter projects
- Change the formatter settings to the default for the latest version of Flutter/Dart

## [7.11.1] - 2025-11-07
### Fix
- Upgrade `vcmrtd` package to `v0.2.4` to fix DG11 parsing issue encountered when reading certain passports

## [7.11.0] - 2025-11-05
### Changed
- Add passport reading and issuance functionality
- Minimum Android API level was bumped from 24 to 26
- Minimum iOS deployment target was bumped from 12.0 to 15.6
- Add support for `openid4vp://` scheme for OpenID4VP sessions
- Upgrade irmago to 0.19.1

### Fix
- Bug that caused attributes to be stored in the wrong order in credential removal logs

### Internal
- Integration tests no longer need to be built or run with the `--dart-define YIVI_INTEGRATION_TEST=true` argument

## [7.10.0] - 2025-10-07
### Changed
- Add support for disclosing SD-JWT VC credentials over the OpenID4VP protocol
- Add support for issuing SD-JWT VC credentials over the IRMA protocol
- Show credential instance count in credential details view
- Upgrade Flutter to 3.35.4
- Minimum Android API level was bumped from 23 to 24
- Upgrade irmago to 0.19.0

### Fixed
- Some padding issues
- Irma configuration assets are now copied more reliably using the asset manager on Android
- Issue that made log logo paths invalid on iOS after each update/recompilation

### Internal
- Alpha builds are now called Yivi Alpha instead of Yivi 2023
- Go logging now consistently shows up when running the app with debugging

## [7.9.0] - 2025-09-19
### Changed
- Show warning to users when disclosing attributes to unverified requestors
- Add changed terms & conditions dialog that shows up when the terms have changed
- Add ability to reorder credential type cards in the data tab with long-press + drag

## [7.8.1] - 2025-05-07
### Changed
- Remove Twitter, GitHub and meetups link from the more tab
- Add feedback for when there are no search results

### Fixed
- Bug in issuing missing credentials while disclosing on Android

## [7.8.0] - 2025-04-09
### Changed
- Add search option to data tab
- Rearrange home screen layout:
  - Remove home page
  - Make the data page the main page
  - Put notifications screen as the third tab in the bottom bar & remove from app bar
- Remove "open QR scanner on launch" setting from the app
- Replace SIDN by Caesar & Yivi in Q&A section, contact info & app descriptions
- Upgrade irmago to 0.18.1

### Fixed
- Fix support for `open.yivi.app` universal links
- Returning from an error screen no longer results in a black screen
- Pressing the QR code scanner button on the pin screen without camera permissions will now show the permissions dialog as expected
- Coming back from session error screen would pop twice due to PopScope

## [7.7.0] - 2025-03-17
### Changed
- Add QR code scanner button to login screen (and move pin screen down a bit in portrait mode)
- Refactor routing system to use GoRouter
- Update irmago to 0.17.0

### Fixed
- Android app links would fail occasionally, giving a "screen not found" error, fixed by the switch to GoRouter

## [7.6.0] - 2025-03-04
### Changed
- Improve screen reader support
- Upgrade Flutter to 3.27.2 (but disabled Impeller on Android)
- Update keyshare server URL to keyshare.yivi.app

### Removed
- Option returnUrl in QR codes (was deprecated for over 5 years; use [client return URLs](https://docs.yivi.app/session-requests#client-return-url) instead)

### Fixed
- Link to Yivi-meetup page not working
- All Flutter related linter warnings (e.g. WillPopScope, context across async gaps & super.key)

### Internal
- Reduce development log bloat by not printing the entire configuration when running in debug mode

## [7.5.7] - 2024-12-13
### Changed
- Upgrade Flutter to 3.24.6
- Upgrade XCode to 16.0
- Use Java 17 to build for Android
- Visual improvements:
  - Add visual feedback on buttons
  - Fix some padding issues in help page
  - Allow swipe to go back on iOS on more pages
  - Raise the tab icons in the navigation bar on modern iOS devices
  - Add adaptive icons to the navigation bar that fill in on select
  - Allow user to scroll in any list even when a single item is present
  - Fix button target for more button on cards
  - Make background color more consistent across pages

## [7.5.6] - 2024-07-22
### Changed
- Increase Android target and compile SDK version to 34

### Security
- Update go toolchain to 1.22.5
- Update irmago to 0.16.0

### Internal
- Bump gomobile to v0.0.0-20240213143359-d1f7d3436075 to fix failing iOS builds
- Fix failing provide-email integration test
- Phase out deprecated GitHub Actions packages

## [7.5.5] - 2023-12-18
### Changed
- Update irmago to version 0.15.1

### Security
- Update go toolchain to 1.21.5

## [7.5.4] - 2023-12-13
### Changed
- Update irmago to version 0.15.0

### Fixed
- irmagobridge's Stop method is not called on iOS when the app is terminated
- Errors related to the keyshare server enrollment not shown to the user
- Requestor schemes and issuer schemes without keyshare server not deletable using the debug screen

### Internal
- Update sentry_flutter to version 7.13.2

## [7.5.3] - 2023-11-16
### Changed
- Include the cause of Android key store exceptions in Sentry reports
- Do not report transport errors to Sentry when updating schemes

### Fixed
- Stacktraces of native Android errors not parsed correctly

## [7.5.2] - 2023-10-26
### Fixed
- IRMA session gets stuck on loading spinner when user confirms PIN code (fixed by updating irmago to 0.14.2)

## [7.5.1] - 2023-10-11
### Changed
- Update irmago to version 0.14.0
- Follow `isULIssueUrl` setting from credential type configuration when opening the issuer website

### Fixed
- Demo test schemes with keyshare server cannot be activated

### Internal
- Upgraded to Flutter 3.13.5
- Upgraded macos runner version to 13 in Github actions
- Added open.yivi.app to associated domains
- Use launchUrl instead of launch from url_launcher since the latter is deprecated
- Upgraded packages and fixed various analyzer warnings

## [7.5.0] - 2023-09-13
### Added
- Credential status notifications
- Added scheme management functionality to the debug screen

### Changed
- Java distribution switch from Adopt to Temurin ([as recommended](https://github.com/actions/setup-java#supported-distributions))
- Update irmago to version 0.13.3
- Changed the message regarding error and app status reporting

### Fixed
- Voice over and accessibility tags are not correctly set on the PIN screen
- Required update screen refers to iTunes Store instead of Apple App Store
- iOS builds fail when using Golang 1.20 ([#117](https://github.com/privacybydesign/irmamobile/issues/117))

### Internal
- Add integration test for declining the credential offer in an issuance session
- Add integration test where two credentials of the same type are present and the user can choose between them
- Add integration test for reset from forgotten PIN scenario
- Add integration test for changing to a longer PIN
- Add integration test for calling session
- Add integration test for declining disclosure
- Add integration test for deletion of a credential
- Add integration test for the reissuing of a credential
- Finished random blind integration test

## [7.4.2] - 2023-06-22
### Fixed
- LoadingScreen StreamBuilder triggers multiple navigation actions
## [7.4.1] - 2023-06-15
### Added
- Show custom error message when the server returns a response indicating that the user is not registered

### Changed
- Replace breaking hyphens in requestor URLs with non-breaking hyphens

### Fixed
- Cold starting the app with a universal link fails to start a session

### Internal
- Refactored the IrmaMobileBridgePlugin from Objective-C to Swift

## [7.4.0] - 2023-05-25
### Added
- Show notification on startup that the app name has changed

### Changed
- Upgrade to Flutter 3
- Bump irmago version to [0.12.5](https://github.com/privacybydesign/irmago/releases/tag/v0.12.5)
- Pin the personal category to the top of credential store
- Report warnings from irmago to Sentry

### Fixed
- QR scanner library is not FOSS ([#163](https://github.com/privacybydesign/irmamobile/issues/163))
- Dutch translations link to English version of the privacy policy
- Some newlines are preceded by whitespace
- App screenshots are not placed in the right directory for FDroid
- Arrow back screen shows a message about signing when doing issuance

### Internal
- Use 'flutter build ipa' in Fastlane to build iOS app
- Bump fastlane version to 2.212.2

## [7.3.1] - 2023-05-04 (in beta 2023-04-26)
### Changed
- Randomize which success graphic is shown
- Set color of browser toolbar in custom tabs on Android to white
- Clarify texts to better distinguish signing sessions from regular disclosure sessions

### Fixed
- Scheme update mechanism is not called at every app start-up
- Anonymous app health information is being collected when error reporting is disabled
- Text could overflow its UI container on the PIN screen
- Options menu to delete data is not visible when data is expired or revoked
- Unsafe irma.SessionError type cast causes panics
- Exclude superfluous x86 library assets from Android app bundle

### Internal
- Bump native_device_orientation Flutter dependency to 1.1.4
- Bump activesupport Ruby dependency to 6.1.7.3
- Improved stability of entering PIN codes in integration tests

## [7.3.0] - 2023-04-11 (in beta 2023-04-05)
### Added
- Setting to select app language

### Changed
- Use Yivi Twitter profile and meetups link

### Fixed
- Only a limited number of activities shown in the activity overview

## [7.2.0] - 2023-04-04 (in beta 2023-03-28)
### Added
- Show notification when camera permissions are denied

### Changed
- User interface of QR scanner screen
- Scale all logos as avatars
- Use the 'add' icon as trailing icon on add data cards
- Build target set to Android 13 (API level 33)

### Fixed
- Increase touchable area and improve responsiveness of PIN inputs
- PIN session token becomes invalid after the PIN is changed
- Prevent black screens to be shown when finishing a session with a clientReturnUrl

## [7.1.0] - in beta 2023-03-22
### Added
- Extra animation during onboarding
- Opt-in for error reporting during onboarding
- Information dialog for invalid credentials that are not obtainable in an online flow

### Changed
- Settings screen: active toggle color changed
- Prefer non-revoked or expired credentials during attribute request flows
- Change choice option no longer visible when only one choice is possible
- New layout for data screen
- Increased safe space on onboarding screens
- Changed remaining IRMA style buttons to Yivi themed versions

### Fixed
- Incorrect return behavior when cancelling session request ([#134](https://github.com/privacybydesign/irmamobile/issues/134))
- Arrow back screen not properly aligned in landscape mode
- PIN incorrect dialog button text not scaling properly
- Voice over - accessibility tags properly set so semantics are working again
- Missing shadow at some UI elements
- Signed message disappears when changing choices in a signature session

## [7.0.1] - in beta 2023-03-09
### Changed
- Illustration on pin forgotten screen is updated
- Category names are no longer shown twice on credential detail screens

### Fixed
- Starting a custom issue wizard fails
- ArrowBackScreen (iOS) is not always closed properly
- Button to re-obtain expired or revoked credentials is missing within a session
- Old log entries may not have a hostnames field ([#103](https://github.com/privacybydesign/irmamobile/issues/103))
- Pretty verifier logos are not shown properly ([#104](https://github.com/privacybydesign/irmamobile/issues/104))
- HistoryRepository: Cannot add to unmodifiable list ([#105](https://github.com/privacybydesign/irmamobile/issues/105))
- SessionScreen: Null check operator used on null value ([#111](https://github.com/privacybydesign/irmamobile/issues/111))

## [7.0.0] - in beta 2023-02-20
### Added
- First public release styled with new Yivi brand
- New user interface and usability improvements
- Improved attribute request flow
- Secure PIN logic (warns when users select an insecure PIN)

Please note: Some graphics are linked to the IRMA scheme and will show placeholder icons until this version is released to production. The release date is 2023-04-04.

## [6.4.1] - 2023-02-16 (in beta 2023-02-14)
### Fixed
- Leftover 'oldscheme...' and 'tempscheme...' directories cause issues when parsing IrmaConfiguration ([privacybydesign/irmago#284](https://github.com/privacybydesign/irmago/issues/284))

## [6.4.0] - 2023-02-09 (in beta 2023-01-23)
### Added
- Use the device's Trusted Execution Environment / Secure Enclave as additional security factor for the PIN authentication
- 'IRMA becomes Yivi' announcement

### Fixed
- Bug in error message parsing causes panics ([#28](https://github.com/privacybydesign/irmamobile/issues/28))
- Issuer schemes can get out-of-sync after interrupted scheme update ([#66](https://github.com/privacybydesign/irmamobile/issues/66))
- Avoid gocron panics in revocation code during irmaclient startup ([privacybydesign/irmago#249](https://github.com/privacybydesign/irmago/pull/249))

## [6.3.3] - 2023-01-23 (in beta 2022-12-16)
### Added
- Possibility to run integration tests on Android with JUnit using a test environment of the keyshare server

### Changed
- Updated irmago dependency
- Moved active development and CI/CD workflows to GitHub

### Fixed
- Typo in English texts on 'About IRMA' screen

## [6.3.2] - 2022-09-23 (in beta 2022-09-20)
This release only includes iOS changes.

### Changed
- Enforce that minimum iOS version has been increased to 12

### Fixed
- App crashes on iOS12 devices due to missing secure enclave functionality

## [6.3.1] - 2022-09-20 (in beta 2022-08-29)
### Changed
- Remove 'account' from explanations

## [6.3.0] - 2022-08-29 (in beta 2022-07-06)
### Added
- The internal storage of attributes and previous session data is now encrypted

### Changed
- Minimum iOS version increased to iOS 12

### Fixed
- Fixed the app not locking after 5 minutes on some devices

## [6.2.4] - in beta 2022-04-12
### Added
- New preference in Settings screen on Android to enable screenshots

### Changed
- When the full session request is not entirely visible, the disabled "Yes" button has changed to a "More" button that scrolls down

### Fixed
- Switched to external browser for iDIN issuance on Android to avoid issues with toggling to bank app

### Security
- Disallow TLS cipher suites that are no longer considered secure

## [6.2.3] - 2022-01-10 (in beta 2022-01-06)
### Fixed
- Fixed crash on Android 6 when scanning QR codes
- Fixed session screen not updating when issuing a non-singleton during disclosure
- Fixed race condition on Android causing it sometimes to not pick up the universal link during startup

## [6.2.2] - 2021-12-24 (in beta 2021-11-30)
### Added
- Integration tests (partly) for the following screens: about, enrollment, history, issuance, PIN entry, settings, wallet

### Changed
- Improved session screen when specific attribute values are requested that are not present
- Improved return URL and return phone number handling
- Partially migrated to null-safe Dart

### Fixed
- HTTPS connections with servers using Let's Encrypt TLS certificates should now again work on Android 7-
- Fixed bug where universal link was sometimes dropped on iOS when app was not already running
- Fixed glitch in history screen due to null deref when showing issuance of revokable credential
- Universal links to other apps should work again
- Order of cards in the wallet is now always stable

## [6.2.1] - 2021-11-30 (in beta 2021-08-27)
### Changed
- Migrated to Flutter 2
- Small improvements to English texts
- Made some error cases non-reportable

### Fixed
- Crash on session requests containing non-attribute disclosures (e.g. "irma-demo.MijnOverheid.fullName" instead of "irma-demo.MijnOverheid.fullName.familyname")

## [6.2.0] - 2021-08-27 (in beta 2021-08-02)
### Added
- Support for device pairing to protect against shoulder surfing (QR code stealing)

### Fixed
- Several small bug fixes

## [6.1.2] - 2021-08-02 (in beta 2021-07-15)
### Fixed
- Keyboard not reappearing during enrollment when toggling away and back from/to app
- Make email notice after enrollment scrollable on small screens
- On expired cards that cannot be refreshed, change refresh button into remove button

## [6.1.1] - 2021-07-08 (in beta 2021-06-09)
### Changed
- Decreased header size of card info screen (from "Adding cards") and wizard screen
- Decreased logging to system log

### Fixed
- Bug leading to some logs not being shown in error screen

## [6.1.0] - in beta 2021-03-26
### Added
- Support for human-readable verifier names, optionally including logo
- Support for issuance wizards for obtaining a sequence of cards

### Fixed
- Fixed in-app SMS issuance website disappearing when toggling away from and back to the app
- Various other bug fixes and improvements

## [6.0.12] - 2021-03-17 (in beta 2021-02-03)
### Changed
- Various accessibility improvements
- Made text of refuse button in session screen more neutral

### Fixed
- Small bugfix in QR code scanner
- Keyboard on PIN screen vanishing in some cases

## [6.0.11] - 2021-01-20 (in beta 2021-01-15)
### Changed
- Improved usability of app for screen reader users
- Session done screen now closes automatically when closing app

### Fixed
- Several small bugs that would occasionally cause the app to hang

## [6.0.10] - 2020-11-13 (in beta 2020-10-30)
### Added
- Implemented translation of yes/no attribute values
- During disclosure, allow issuance of additional card instances (for cards that support so, e.g. email) to allow users to disclose attribute values they do not yet have

### Changed
- Improved clarity of error screen for common cases
- Use in-app browser for AGB card
- Indicated headers as such for screen reader for visually impaired
- Improve grays and colors for more contrast in QR scanner

### Fixed
- Several rare issues that caused crashes
- Tooltips during enrollment
- Solved bug that could freeze the GUI in case of slow IRMA server
- Use external browser for links to MyIRMA and demo's in Help and About IRMA screens
- Bug that would cause disclosure options to swap order during a specific case in disclosure sessions
- Bug making it impossible to issue AGB card during disclosure if the user did not already have an AGB card


## [6.0.9] - 2020-10-07 (in beta 2020-09-15)
### Added
- Automatically starting the QR scanner when enabled from settings screen

### Changed
- Switched browser type used when starting issuance from app

## [6.0.8] - 2020-09-11 (in beta 2020-09-03)
### Fixed
- Various small bug fixes


## [6.0.5] - in beta 2020-08-07
### Fixed
- Small race conditions during session start


## [6.0.4] - 2020-08-20 (in beta 2020-07-22)
### Fixed
- App crashing immediately after starting it
- Clarified message when requested information doesn't match what the user has
- Fixed crash on requesting only information the user does not have and can no longer obtain

## [6.0.3] - 2020-07-21 (in beta 2020-07-07)
### Fixed
- Layout issue of wallet on phones with large notches


## [6.0.2] - 2020-06-30 (in beta 2020-06-17)
### Fixed
- Issue that caused keyboard to disappear on some android devices
- Incorrect back icon on history screen


## [6.0.1] - 2020-06-03 (in beta 2020-06-03)
### Fixed
- Missing text in combined issuance-disclosure sessions


## [6.0.0] - 2020-06-03 (in beta 2020-05-30)
### Changed
- Completely new look for the app

### Added
- When missing or expired attributes are requested, they can now be retrieved and disclosed during the session
- Authentication by phone with IRMA calling

### Fixed
- Log screen now shows all log items
- Various bug fixes

[Unreleased]: https://github.com/privacybydesign/irmamobile/compare/v8.6.1...HEAD
[8.6.1]: https://github.com/privacybydesign/irmamobile/compare/v8.6.0...v8.6.1
[8.6.0]: https://github.com/privacybydesign/irmamobile/compare/v8.5.1...v8.6.0
[8.5.1]: https://github.com/privacybydesign/irmamobile/compare/v8.5.0...v8.5.1
[8.5.0]: https://github.com/privacybydesign/irmamobile/compare/v8.4.0...v8.5.0
[8.4.0]: https://github.com/privacybydesign/irmamobile/compare/v8.3.3...v8.4.0
[8.3.3]: https://github.com/privacybydesign/irmamobile/compare/v8.3.2...v8.3.3
[8.3.2]: https://github.com/privacybydesign/irmamobile/compare/v8.3.1...v8.3.2
[8.3.1]: https://github.com/privacybydesign/irmamobile/compare/v8.3.0...v8.3.1
[8.3.0]: https://github.com/privacybydesign/irmamobile/compare/v8.2.1...v8.3.0
[8.2.1]: https://github.com/privacybydesign/irmamobile/compare/v8.2.0...v8.2.1
[8.2.0]: https://github.com/privacybydesign/irmamobile/compare/v8.1.2...v8.2.0
[8.1.2]: https://github.com/privacybydesign/irmamobile/compare/v8.1.1...v8.1.2
[8.1.1]: https://github.com/privacybydesign/irmamobile/compare/v8.1.0...v8.1.1
[8.1.0]: https://github.com/privacybydesign/irmamobile/compare/v8.0.0...v8.1.0
[8.0.0]: https://github.com/privacybydesign/irmamobile/compare/v7.13.5...v8.0.0
[7.13.5]: https://github.com/privacybydesign/irmamobile/compare/v7.13.4...v7.13.5
[7.13.4]: https://github.com/privacybydesign/irmamobile/compare/v7.13.3...v7.13.4
[7.13.3]: https://github.com/privacybydesign/irmamobile/compare/v7.13.2...v7.13.3
[7.13.2]: https://github.com/privacybydesign/irmamobile/compare/v7.13.1...v7.13.2
[7.13.1]: https://github.com/privacybydesign/irmamobile/compare/v7.13.0...v7.13.1
[7.13.0]: https://github.com/privacybydesign/irmamobile/compare/v7.12.1...v7.13.0
[7.12.1]: https://github.com/privacybydesign/irmamobile/compare/v7.12.0...v7.12.1
[7.12.0]: https://github.com/privacybydesign/irmamobile/compare/v7.11.2...v7.12.0
[7.11.2]: https://github.com/privacybydesign/irmamobile/compare/v7.11.1...v7.11.2
[7.11.1]: https://github.com/privacybydesign/irmamobile/compare/v7.11.0...v7.11.1
[7.11.0]: https://github.com/privacybydesign/irmamobile/compare/v7.10.0...v7.11.0
[7.10.0]: https://github.com/privacybydesign/irmamobile/compare/v7.9.0...v7.10.0
[7.9.0]: https://github.com/privacybydesign/irmamobile/compare/v7.8.1...v7.9.0
[7.8.1]: https://github.com/privacybydesign/irmamobile/compare/v7.8.0...v7.8.1
[7.8.0]: https://github.com/privacybydesign/irmamobile/compare/v7.7.0...v7.8.0
[7.7.0]: https://github.com/privacybydesign/irmamobile/compare/v7.6.0...v7.7.0
[7.6.0]: https://github.com/privacybydesign/irmamobile/compare/v7.5.7...v7.6.0
[7.5.7]: https://github.com/privacybydesign/irmamobile/compare/v7.5.6...v7.5.7
[7.5.6]: https://github.com/privacybydesign/irmamobile/compare/v7.5.5...v7.5.6
[7.5.5]: https://github.com/privacybydesign/irmamobile/compare/v7.5.4...v7.5.5
[7.5.4]: https://github.com/privacybydesign/irmamobile/compare/v7.5.3...v7.5.4
[7.5.3]: https://github.com/privacybydesign/irmamobile/compare/v7.5.2...v7.5.3
[7.5.2]: https://github.com/privacybydesign/irmamobile/compare/v7.5.1...v7.5.2
[7.5.1]: https://github.com/privacybydesign/irmamobile/compare/v7.5.0...v7.5.1
[7.5.0]: https://github.com/privacybydesign/irmamobile/compare/v7.4.2...v7.5.0
[7.4.2]: https://github.com/privacybydesign/irmamobile/compare/v7.4.1...v7.4.2
[7.4.1]: https://github.com/privacybydesign/irmamobile/compare/v7.4.0...v7.4.1
[7.4.0]: https://github.com/privacybydesign/irmamobile/compare/v7.3.1...v7.4.0
[7.3.1]: https://github.com/privacybydesign/irmamobile/compare/v7.3.0...v7.3.1
[7.3.0]: https://github.com/privacybydesign/irmamobile/compare/v7.2.0...v7.3.0
[7.2.0]: https://github.com/privacybydesign/irmamobile/compare/v7.1.0...v7.2.0
[7.1.0]: https://github.com/privacybydesign/irmamobile/compare/v7.0.1...v7.1.0
[7.0.1]: https://github.com/privacybydesign/irmamobile/compare/v7.0.0...v7.0.1
[7.0.0]: https://github.com/privacybydesign/irmamobile/compare/v6.4.1...v7.0.0
[6.4.1]: https://github.com/privacybydesign/irmamobile/compare/v6.4.0...v6.4.1
[6.4.0]: https://github.com/privacybydesign/irmamobile/compare/v6.3.3...v6.4.0
[6.3.3]: https://github.com/privacybydesign/irmamobile/compare/v6.3.2...v6.3.3
[6.3.2]: https://github.com/privacybydesign/irmamobile/compare/v6.3.1...v6.3.2
[6.3.1]: https://github.com/privacybydesign/irmamobile/compare/v6.3.0...v6.3.1
[6.3.0]: https://github.com/privacybydesign/irmamobile/compare/v6.2.4...v6.3.0
[6.2.4]: https://github.com/privacybydesign/irmamobile/compare/v6.2.3...v6.2.4
[6.2.3]: https://github.com/privacybydesign/irmamobile/compare/v6.2.2...v6.2.3
[6.2.2]: https://github.com/privacybydesign/irmamobile/compare/v6.2.1...v6.2.2
[6.2.1]: https://github.com/privacybydesign/irmamobile/compare/v6.2.0...v6.2.1
[6.2.0]: https://github.com/privacybydesign/irmamobile/compare/v6.1.2...v6.2.0
[6.1.2]: https://github.com/privacybydesign/irmamobile/compare/v6.1.1...v6.1.2
[6.1.1]: https://github.com/privacybydesign/irmamobile/compare/v6.1.0...v6.1.1
[6.1.0]: https://github.com/privacybydesign/irmamobile/compare/v6.0.12...v6.1.0
[6.0.12]: https://github.com/privacybydesign/irmamobile/compare/v6.0.11...v6.0.12
[6.0.11]: https://github.com/privacybydesign/irmamobile/compare/v6.0.10...v6.0.11
[6.0.10]: https://github.com/privacybydesign/irmamobile/compare/6be351c9...v6.0.10
[6.0.9]: https://github.com/privacybydesign/irmamobile/compare/7f53f7cb...6be351c9
[6.0.8]: https://github.com/privacybydesign/irmamobile/compare/b94760ce...7f53f7cb
[6.0.5]: https://github.com/privacybydesign/irmamobile/compare/fe61622a...b94760ce
[6.0.4]: https://github.com/privacybydesign/irmamobile/compare/2b66156e...fe61622a
[6.0.3]: https://github.com/privacybydesign/irmamobile/compare/b03eed86...2b66156e
[6.0.2]: https://github.com/privacybydesign/irmamobile/compare/ad77578c...b03eed86
[6.0.1]: https://github.com/privacybydesign/irmamobile/compare/5c6dc0c4...ad77578c
[6.0.0]: https://github.com/privacybydesign/irmamobile/tree/5c6dc0c4c
