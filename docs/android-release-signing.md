# Android releases: stable signing and updates

The package ID remains `com.maynbyte.lancoopcardparty`, and the published asset remains `uno-party.apk`. Version codes must increase for subsequent releases. Version 1.4.1 (code 6) is the proposed first stable release.

**Existing debug APKs are not compatible with a new signing key.** Past GitHub Actions runs generated separate debug keys, and the private keys were not saved as artifacts. Two actual builds of version 1.4.0 (code 5) were confirmed to have different certificates. Android cannot accept an ordinary update from those installations with a new signer. Do not uninstall an existing copy just to update: that deletes its local profile, audio, and other app settings. Before the first public stable release, plan the transition with anyone using an older APK. Record or back up recoverable settings separately; this change does not add an import/export feature or guarantee migration of old data. If an exact legacy signing key is available, preserve it and evaluate that build separately. Do not circulate or reuse the disposable CI test keys.

## One-time owner setup (before merge/publish)

1. Generate or recover the intended **owner-controlled release key** on a trusted computer. For a new key, use JDK `keytool -genkeypair -v -storetype PKCS12 -keystore uno-release.p12 -alias uno-release -keyalg RSA -keysize 3072 -validity 10000`. Enter a strong password at the prompt. Store the keystore, alias and password in an encrypted backup/password manager. Never commit or upload the key to the repository or chat. PKCS12 commonly uses the same password for the key and store.
2. Export the public certificate and SHA-256 fingerprint locally, e.g. on Linux/macOS:
   ```sh
   keytool -exportcert -keystore uno-release.p12 -alias uno-release | sha256sum
   ```
   Use the 64-character hex digest (no colons) for the pinned certificate.
3. In GitHub repository **Settings → Environments**, create `android-release`, restrict deployments to `main`, and require reviewer approval if supported. Create these environment secrets (not code):
   - `ANDROID_KEYSTORE_BASE64`: base64 of the private keystore file, without newlines. Enter via GitHub's secure Secrets UI or trusted local GitHub CLI. Base64 is not encryption.
   - `ANDROID_KEY_ALIAS`
   - `ANDROID_STORE_PASSWORD`
   - `ANDROID_KEY_PASSWORD`
   
   Create the environment variable `ANDROID_SIGNING_CERT_SHA256` with the public fingerprint. No key or secret is needed for branch validation. The production signing step fails on missing credentials or a mismatched certificate, with no debug-key fallback.
4. Review the migration plan and branch test results before merging.

## Publishing (only after explicit approval)

After merging, open **Actions → Build Android APK → Run workflow** on `main`, select `publish`, and only for the initial stable release select `first_stable_release` after acknowledging the legacy limitation. That job is gated to manual runs on main and requires the upgrade test to pass first. Each later release uses a new `android-v<versionName>` tag pointing to the exact build commit, without clobbering the old release or reusing version codes. The workflow compares the release certificate and higher version code against the previous stable APK. The old `v1.0.0` tag and asset are left intact. Normal main pushes and pull requests do not publish or use release credentials.

## Validation and upgrade test

The branch CI exports real x86_64 Godot debug test APKs in two version codes, signs both using the same disposable key and the same signing script used for production, and validates their certificates and metadata. It also checks that the pinned fingerprint rejects an unexpected signer. CI also builds and signs an ARM64 release candidate using the disposable key to exercise the production export path. Then a fresh Android emulator installs the baseline, writes a marker in private app storage, upgrades in place, checks the marker and version code, and attempts an APK signed with a different key (expected rejection). No test key or test APK is published to GitHub Releases. This proves the ordinary Android upgrade mechanism, not a migration from old public debug builds or a physical ARM phone test.

Before sharing a stable release, verify its signing certificate using `apksigner verify --print-certs uno-party.apk`. On a disposable ARM test device, install one stable release, set a profile and audio volumes, install the next stable release without uninstalling, and confirm those settings and LAN play survive. Keep the same key and fingerprint indefinitely.
