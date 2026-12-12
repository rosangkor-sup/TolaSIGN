# TolaSIGN

![TolaSIGN](docs/hero.png)

**TolaSIGN** is a local-first iOS app for re-signing `.ipa` files with your own Apple certificate and provisioning profile. Import a `.p12`, a `.mobileprovision`, and an IPA; TolaSIGN validates the pair, re-signs the app bundle with [zsign](https://github.com/zhlynn/zsign) on-device, embeds the profile, and writes a signed IPA you can hand to an installer.

It is built for personal development, testing, and apps you own or have permission to modify. It is **not** a certificate provider, a piracy tool, or a way around Apple's signing checks.

> **Status:** v0.1 MVP. The signing path is complete. The project is designed to build with Xcode 16 / XcodeGen and GitHub Actions, but it has not been compiled on this Windows machine. The first real compile happens in CI or on a Mac.

---

## The install step (please read)

You asked for an app that signs an IPA **and installs it directly**. TolaSIGN can do the signing; the direct-install half is constrained by iOS itself:

- Apple gives sandboxed apps **no public API to install another app**. Apps cannot silently write to the Home Screen.
- OTA installation (`itms-services`) needs an HTTPS manifest signed by a certificate the iPhone trusts. A local HTTP server or a self-signed certificate is rejected. iOS 18+ also adds entitlement requirements around local serving and opening the install URL.
- The SideStore-style on-device route works through a VPN plus a lockdown pairing file, then AFC/installation commands. That needs extra setup, restricted Network Extension entitlements, and a computer for the initial pairing.

So v0.1 does the reliable part: **it produces a correctly signed IPA and gives you a one-tap share sheet**, plus an install guide for SideStore, AltStore, Sideloadly, Finder/Configurator, and TrollStore. This is the same handoff used by other on-device signers.

If direct install is a hard requirement, the next step is the pairing-based installer. It is a separate project-sized feature; see [Roadmap](#roadmap).

---

## Features

- Import a `.p12` / `.pfx` and matching `.mobileprovision` with a password.
- Open `.p12`, `.mobileprovision`, `.cer`, and `.ipa` files directly from the iOS Files app.
- Load an optional `.cer` / `.crt` public certificate (signing still needs the `.p12` private key).
- Validate that the certificate belongs to the profile, that the profile is for iOS, and that it has not expired.
- Keep the `.p12` password in **Keychain**, not in the project or a plist.
- Import an IPA and read its bundle ID, name, version, minimum iOS, size, and icon without uploading it.
- Re-sign the app bundle and all nested Mach-O binaries with zsign.
- Embed the provisioning profile and verify the new signature.
- Optional overrides: bundle identifier, display name, version.
- Optional “remove app extensions” fallback for IPAs whose extensions need separate profiles.
- Save signed IPAs to **Files → On My iPhone → TolaSIGN → Signed**.
- Share/save the signed IPA, or follow the built-in install guide.
- Everything runs locally. No account, no server, no analytics, no network requirement.

---

## Requirements

**To use TolaSIGN**

- iPhone or iPad running iOS 16 or later.
- An Apple signing certificate exported as `.p12` (with its password and private key) and a matching `.mobileprovision`. If the certificate only exists in the Windows certificate store, export it first with **Certificates → Export → Personal Information Exchange (.pfx)**.
- A development or ad hoc profile that includes your device's UDID, or an enterprise/in-house profile. An App Store distribution profile is not installable directly on a device.
- A way to install the signed result: SideStore/AltStore, Sideloadly, Finder/Apple Configurator, or TrollStore (supported iOS versions only).

**To build TolaSIGN**

- macOS with Xcode 16+, or a GitHub repository with Actions enabled.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
- An Apple signing identity/profile that allows TolaSIGN's bundle ID (`com.tola.tolasign` by default), or a free Apple ID via Sideloadly.

No jailbreak is required.

---

## Build the app

### Option A — GitHub Actions (no Mac needed to build)

1. Create a new GitHub repository and push this folder.
2. Open **Actions → Build unsigned IPA → Run workflow**.
3. Wait for the job to finish and download the **TolaSIGN-unsigned-ipa** artifact.
4. Unzip it to get `TolaSIGN-unsigned.ipa`.

The workflow builds with code signing disabled, so the artifact is unsigned. You sign it during installation with your own certificate.

### Option B — Mac with Xcode

```bash
brew install xcodegen
xcodegen generate
open TolaSIGN.xcodeproj
```

Select your development team in **Signing & Capabilities**, choose your iPhone, and Run. Or build an unsigned IPA from the command line:

```bash
bash scripts/build-unsigned-ipa.sh
```

### Change the bundle ID

TolaSIGN defaults to `com.tola.tolasign`. The profile used to install TolaSIGN must allow that identifier, either explicitly or through a wildcard.

- To use an existing profile for a different App ID, create a new App ID + provisioning profile for `com.tola.tolasign`, **or**
- Change `PRODUCT_BUNDLE_IDENTIFIER` in [`project.yml`](project.yml) to match your profile, then rebuild.

TolaSIGN has no restricted entitlements, so a wildcard development profile works well.

---

## Install TolaSIGN itself

Use whichever installer you already trust. On Windows, **Sideloadly** is the usual route:

1. Install Apple's device drivers (iTunes from Apple or the Apple Devices app from Microsoft Store).
2. Connect the iPhone, unlock it, and tap **Trust**.
3. Open Sideloadly and drag in `TolaSIGN-unsigned.ipa`.
4. Select your `.p12` and `.mobileprovision`, enter the `.p12` password, and start.
   - Sideloadly can also use a free Apple ID and create a development profile; in that case the signature lasts 7 days.
5. On the iPhone, trust the developer certificate under **Settings → General → VPN & Device Management**.
6. On iOS 16+, enable **Settings → Privacy & Security → Developer Mode** if you are using a development-signed build.
7. Launch TolaSIGN.

If installation fails, the usual causes are:

- The profile's App ID does not match TolaSIGN's bundle ID.
- The iPhone's UDID is not in the profile.
- The certificate and profile do not belong together.
- The profile is expired or is an App Store distribution profile.
- The certificate is not trusted on the device.

---

## Use TolaSIGN

First, move the `.p12`, the `.mobileprovision`, and the IPA you want to sign onto the iPhone (AirDrop, iCloud Drive, Files, or any file provider). TolaSIGN imports them from the Files picker; it never asks for an Apple ID.

You can also tap a supported file in **Files → Share → TolaSIGN** (or **Open in TolaSIGN**). TolaSIGN routes `.ipa` files to the import library, and `.p12` / `.mobileprovision` / `.cer` files to the certificate importer.

1. **Certificates → +**
   - Choose the `.p12`.
   - Choose the matching `.mobileprovision`.
   - Optionally choose a `.cer` / `.crt` to load the public certificate. A `.cer` alone cannot sign; it has no private key.
   - Enter the `.p12` password and an optional display name.
   - TolaSIGN checks the team ID and certificate bytes against the profile before saving.

2. **Import an IPA**
   - From the Home or Library screen, choose an `.ipa` from Files.
   - TolaSIGN reads the bundle metadata and icon.

3. **Sign**
   - Tap **Sign an IPA**, choose the app and certificate.
   - If the profile has an explicit App ID that differs from the app, TolaSIGN pre-fills the profile's bundle ID. Review the warning before continuing.
   - Expand **Advanced options** to override the bundle ID, display name, or version, or to remove app extensions.
   - Tap **Sign IPA** and keep the app open.

4. **Export**
   - Tap **Share / Save IPA** and save it to Files, AirDrop it, or share it to SideStore/AltStore.
   - Or open **How to install** for the available install paths.

5. **Install**
   - **SideStore / AltStore:** share the IPA into the app, or use its own import button.
   - **Sideloadly:** connect the iPhone and sign/install with the same certificate.
   - **Finder / Apple Configurator:** open the IPA on a Mac with the device connected.
   - **TrollStore:** only on iOS versions that TrollStore supports.

---

## Certificate and profile rules

| Rule | Why it matters |
| --- | --- |
| `.p12` is the signing identity | A `.cer` contains only the public certificate. Without the private key inside the `.p12`, TolaSIGN cannot sign. |
| Profile must include the iPhone's UDID | Development and ad hoc profiles only install on listed devices. |
| Certificate must be inside the profile | iOS checks that the app was signed by an allowed certificate. |
| Bundle ID must match the profile | An explicit App ID allows one identifier; a wildcard allows matching identifiers. |
| Profile must not be expired | Installation fails after the profile expires. |
| Extensions need compatible profiles | A single-profile sign can fail for apps with widgets, share extensions, or watch apps; use **Remove app extensions** as a fallback. |
| App Store IPAs may be encrypted | A FairPlay-encrypted App Store binary cannot run after re-signing. Use a decrypted IPA you have the right to modify. |

**Free vs paid accounts:** a free Apple ID signature expires after 7 days and has a small app limit. A paid Apple Developer account typically gives one year (or the profile's expiration). TolaSIGN shows the profile's remaining days.

**Export compatibility:** TolaSIGN uses `SecPKCS12Import` for the `.p12`. If your `.p12` was exported by OpenSSL 3 with modern AES-256/PBKDF2 defaults, older iOS versions (17.5 and earlier) can reject it even with the right password. Re-export with `-legacy`, or use a `.p12` exported from Keychain Access.

---

## Troubleshooting

**The import picker opens, but files are greyed out or tapping a file does nothing.**
Update to the build that includes the `.item` picker change. In the picker, tap **Browse**, then **On My iPhone** or **iCloud Drive**. If a file shows a cloud icon, tap it to download it before selecting. The files must already be on the iPhone; the picker cannot see files that exist only on a Windows PC or in GitHub.

**“A .cer cannot be used to sign.”**
That is expected. A `.cer` is only the public certificate. Export the identity as a `.p12` / `.pfx` **with its private key** and import that instead. The `.cer` row in TolaSIGN is for inspection only.

**“The .p12 certificate is not one of the certificates inside this profile.”**
The profile was generated for a different certificate. Export the certificate that appears in the profile, or regenerate the profile with this certificate.

**“The profile is for X, but this app is Y.”**
Use a wildcard profile, change the app's bundle ID to the profile's explicit App ID, or import a profile that matches the app.

**Signing succeeds but installation fails.**
Check the UDID, profile type, certificate trust, Developer Mode (iOS 16+), and expiration. App Store distribution profiles cannot be installed directly.

**The app installs but crashes on launch.**
The IPA may be FairPlay-encrypted, or it may depend on entitlements/extensions that were not signed correctly. Try a decrypted IPA and the extension-removal fallback.

**zsign fails.**
Confirm the `.p12` password, certificate/profile match, profile expiration, and that the IPA is not damaged. Advanced apps with multiple extensions may need per-extension profiles, which v0.1 does not support.

**The app says the certificate files or password are missing.**
Delete and re-import the certificate. The Keychain item or the stored files may have been removed.

---

## Security and privacy

- No network calls, no account, no analytics.
- The `.p12` and `.mobileprovision` are stored in the app container with iOS file protection.
- The `.p12` password is stored as a Keychain item with `AfterFirstUnlockThisDeviceOnly`.
- Deleting a certificate removes its files and Keychain password.
- Signed and imported IPAs live in the app's Documents folder so you can access them in Files.
- The app does not verify certificate revocation (OCSP) in v0.1.
- Signing an IPA does **not** make it safe. Only sign apps you trust and have the right to modify.

---

## Architecture

```
TolaSIGN/
├── App/                 SwiftUI entry point and tabs
├── Models/              Certificates, imported/signed apps, signing options
├── Services/            Certificate/profile validation, IPA inspection, zsign engine
├── Views/               Home, sign flow, result, library, certificates, settings, install guide
└── Resources/           Info.plist, app icon, accent/launch colors
```

The signing flow:

1. Copy the IPA into the app container and inspect `Payload/*.app/Info.plist`.
2. Extract the IPA with ZIPFoundation into a private temporary folder.
3. Validate the profile's App ID against the target bundle ID.
4. Call the zsign Swift package to sign the `.app` bundle, embed `embedded.mobileprovision`, and re-sign nested Mach-O binaries.
5. Verify the bundle identifier and code signature.
6. Repack the `Payload` folder into a new `.ipa` and save it to Documents/Signed.

Key files:

- [`SigningEngine.swift`](TolaSIGN/Services/SigningEngine.swift)
- [`CertificateInspector.swift`](TolaSIGN/Services/CertificateInspector.swift)
- [`ProvisioningProfile.swift`](TolaSIGN/Services/ProvisioningProfile.swift)
- [`SignFlowView.swift`](TolaSIGN/Views/SignFlowView.swift)
- [`project.yml`](project.yml)

Dependencies:

- **zsign** by zhlynn — MIT — [github.com/zhlynn/zsign](https://github.com/zhlynn/zsign)
- **Zsign Swift package** by khcrysalis — MIT — [github.com/khcrysalis/Zsign-Package](https://github.com/khcrysalis/Zsign-Package) (branch `package`)
- **ZIPFoundation** by Thomas Zoechling — MIT — [github.com/weichsel/ZIPFoundation](https://github.com/weichsel/ZIPFoundation)

[Feather](https://github.com/khcrysalis/Feather) was useful as a reference for how on-device signing apps are structured; TolaSIGN does not include Feather's GPL code.

---

## Validation

On any machine with Python 3:

```bash
python scripts/validate.py
python scripts/check_encoding.py
```

This checks the plists, asset-catalog JSON, XcodeGen spec shape, view definitions, bracket balance in the Swift sources, and UTF-8 encoding. It is not a compiler. The GitHub Actions job is the first full compile and link.

---

## Known limitations and roadmap

**v0.1 limitations**

- No direct in-app install. iOS does not expose that capability to sandboxed apps; see [The install step](#the-install-step-please-read).
- One certificate/profile per signing job.
- No per-extension profiles (the extension-removal fallback is available).
- No tweak/dylib injection.
- No OCSP/revocation check.
- No encrypted/FairPlay IPA decryption.
- English-only UI.
- Large IPAs require free disk space roughly equal to the IPA plus the extracted bundle.
- TolaSIGN writes `embedded.mobileprovision` after zsign finishes because zsign builds differ in how they handle that flag. Sideloadly/SideStore re-sign or re-inject the profile during install, which is why they are the recommended handoff.

**Roadmap**

- Pairing/AFC installer (SideStore-style VPN + pairing file) for true on-device install.
- Per-extension provisioning profiles.
- Tweak and dylib injection.
- Certificate revocation checks.
- OTA manifest server for trusted HTTPS hosts.
- Import/export of signing presets.

---

## Disclaimer

TolaSIGN is an independent local signing utility. It does not provide certificates, bypass Apple's signing checks, or condone piracy. You are responsible for complying with the Apple Developer Program terms that apply to your certificate and for only signing apps you own or have permission to modify.

## License

MIT. See [`LICENSE`](LICENSE).
