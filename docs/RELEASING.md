# Releasing Aestheticy for Windows

This document explains how Aestheticy Windows releases are built, packaged, and verified using [release-windows.yml](../.github/workflows/release-windows.yml) and [aestheticy.iss](../installer/aestheticy.iss).

## Release Packaging Overview

Every release produces five assets (three core binaries/checksums plus two signed auto-update metadata files):

- `Aestheticy-Setup-<version>.exe` — Per-user Windows x64 Inno Setup installer (`PrivilegesRequired=lowest`, installs to `%LOCALAPPDATA%\Programs\Aestheticy`).
- `Aestheticy-<version>-portable.zip` — Portable folder archive (`Aestheticy-<version>-portable\`) containing `aestheticy.exe`, Flutter/plugin binaries, and app-local VC++ runtime DLLs.
- `SHA256SUMS.txt` — SHA-256 checksums for the installer and portable archive.
- `latest.json` — UTF-8 (no BOM, LF) signed-update manifest matching schema v1 in [update_manifest.dart](../lib/features/update/update_manifest.dart) (`schema`, `version`, `build`, `releasedAt`, `notes`, `pageUrl`, `installer.{url,sha256,size}`).
- `latest.json.sig` — Base64-encoded 64-byte Ed25519 signature over the exact raw bytes of `latest.json` (produced only when both `RELEASES_REPO_TOKEN` and `UPDATE_SIGNING_KEY` secrets are configured).

Fixed installer identity:

- **AppId GUID:** `{93B57A42-31F4-4869-8223-6B14D2241710}` (must remain unchanged across releases so upgrades replace in place).
- **Executable:** `aestheticy.exe` (`BINARY_NAME` in `windows/CMakeLists.txt`).
- **VC++ Runtime:** `vcruntime140.dll`, `vcruntime140_1.dll`, and `msvcp140.dll` are copied app-local next to `aestheticy.exe` if not already present in the Flutter release bundle, so users do not need to install a separate VC++ Redistributable.
- **Code Signing:** Not yet enabled. `release-windows.yml` includes a guarded TODO placeholder step that activates only when `WINDOWS_SIGN_PFX` and `WINDOWS_SIGN_PASSWORD` secrets are configured. Until signing is implemented, Windows Defender SmartScreen may warn on first run.

## How to Cut a Release

1. **Ensure `main` is green:** Verify `flutter analyze`, `flutter test`, and the normal CI workflow (`.github/workflows/build-windows.yml`) pass.
2. **Bump the version in `pubspec.yaml`:** Update `version:` (for example, `0.9.1+2` or `0.9.1`), update `CHANGELOG.md` / docs as appropriate, and commit your changes.
   - The workflow strips any `+<build>` suffix when matching semantic version tags (for example, `pubspec.yaml` `0.9.1+2` matches tag `v0.9.1`, and `0.9.1` matches `v0.9.1`). If the tag without `v` does not match, the workflow fails before building.
   - For the update manifest (`latest.json`), `version` is the semver part without `+build`, and `build` is the `+N` integer (or `0` if omitted).
   - If `version` contains `-` (for example, `1.0.0-rc1`), the public draft release is created with `--prerelease` so GitHub's `releases/latest` endpoint never serves it to stable clients.
3. **Write optional release notes:** Create `docs/release-notes/v<version>.md` (UTF-8 Markdown/plain text; capped to 4,000 characters in `latest.json`). If omitted, the workflow falls back to `"Aestheticy <version>"`.
4. **Create and push the version tag:**
   ```powershell
   git tag v0.9.1
   git push origin v0.9.1
   ```
5. **Monitor the `Release Windows` workflow:** Pushing `v*` triggers [.github/workflows/release-windows.yml](../.github/workflows/release-windows.yml), which:
   - runs `flutter pub get`, `flutter analyze`, and the full `flutter test` suite,
   - builds `flutter build windows --release` and deploys missing app-local VC++ runtime DLLs,
   - packages `Aestheticy-<version>-portable.zip`, compiles `Aestheticy-Setup-<version>.exe` (with `UsePreviousTasks=yes` and `/RELAUNCH=1` silent update relaunch), and writes `SHA256SUMS.txt`,
   - generates `build/release-assets/latest.json` (UTF-8 without BOM, LF endings),
   - when `HAS_RELEASES_PUBLISH` is `true` (both `RELEASES_REPO_TOKEN` and `UPDATE_SIGNING_KEY` secrets set): signs `latest.json` -> `latest.json.sig` via `tool/sign_update_manifest.dart`, verifies `latest.json.sig` against the committed public key via `tool/verify_update_manifest.dart`, and fails if `update_config.dart` / `update_public_key.dart` still hold `'REPLACE_ME'` or the wrong owner,
   - uploads the workflow artifacts (`latest.json.sig` included when produced),
   - creates a backup **draft** release in the private repository (unchanged),
   - on tag pushes only when `HAS_RELEASES_PUBLISH` is `true`: creates a **draft** release in the public `<OWNER>/aestheticy-releases` repo with all five assets,
   - writes a summary table and exact manual next steps to `$GITHUB_STEP_SUMMARY`.
   - If `RELEASES_REPO_TOKEN` or `UPDATE_SIGNING_KEY` is missing, the workflow emits a `::notice::` and skips signing/public publishing while the normal build still succeeds.
6. **Test the draft assets before publishing:**
   - Open **Releases** in `<OWNER>/aestheticy-releases` and inspect the draft release for `v<version>`.
   - Verify all five files (`Aestheticy-Setup-<version>.exe`, `Aestheticy-<version>-portable.zip`, `SHA256SUMS.txt`, `latest.json`, `latest.json.sig`) are attached.
   - Test the installer and portable zip locally on a clean Windows user account (see below) and verify `SHA256SUMS.txt`.
   - Optionally verify the signature locally:
     ```powershell
     dart run tool/verify_update_manifest.dart path\to\latest.json path\to\latest.json.sig
     ```
7. **Publish manually in the public repo:** Click **Publish release** on the draft in `<OWNER>/aestheticy-releases` (nothing is ever published automatically).
8. **Verify the update appears from an older installed version:**
   - Open an older installed build of Aestheticy (configured with the same owner and public key), go to **Settings -> Updates**, click **Check now**, and verify `v<version>` appears with the expected release notes.
   - (Optional end-to-end check on a test profile) Click **Download** -> **Install and restart**, confirm playback stops, the installer runs silently preserving prior desktop/Open-with choices (`UsePreviousTasks=yes`), Aestheticy relaunches automatically (`/RELAUNCH=1`), and the new version is shown in **Settings -> Updates**.

### Dry-Run Without Creating a Release

You can run **Actions -> Release Windows -> Run workflow** (`workflow_dispatch`) on any branch. Even if invoked on a tag ref, `workflow_dispatch` is strictly a **dry run**: it builds, packages, generates `latest.json`, signs and verifies `latest.json.sig` (when `HAS_RELEASES_PUBLISH` is `true`), and uploads workflow artifacts **without** creating a release in either repository.

## Rolling Back a Bad Release

Because Aestheticy enforces strict **anti-rollback** (`UpdateManifest.isNewerThan` only offers versions strictly greater than the running version/build), clients will never auto-downgrade:

- **Before publishing (draft):** Unpublish or delete the draft release in `<OWNER>/aestheticy-releases` (and the backup draft in the private repo if needed). Fix the issue, bump the version/build, and cut a new release.
- **After publishing:** Immediately open the bad release in `<OWNER>/aestheticy-releases` and either delete it or mark it as a **pre-release** / **draft** so GitHub's `releases/latest` endpoint stops serving `latest.json` for that version (clients that haven't updated yet will stay on their current version).
- **For users who already installed the bad version:** Fix the bug and publish a new release with a strictly **higher** semantic version (or build number `+N`) so their in-app update checker offers the fixed release automatically.

## Testing the Installer on a Clean Windows User

To verify the installer without risking your main user profile:

1. Create or sign in to a separate standard (non-admin) Windows local user account.
2. Copy `Aestheticy-Setup-<version>.exe` and `SHA256SUMS.txt` to that account and verify the checksum:
   ```powershell
   Get-FileHash .\Aestheticy-Setup-<version>.exe -Algorithm SHA256
   ```
3. Run `Aestheticy-Setup-<version>.exe`:
   - Confirm no UAC administrator prompt appears (`PrivilegesRequired=lowest`).
   - Confirm the default install location is `%LOCALAPPDATA%\Programs\Aestheticy`.
   - Optionally check **Create a desktop shortcut** or **Add Aestheticy to the Open with menu for audio files** (both are unchecked by default).
   - Confirm Start Menu shortcut (`Aestheticy`) is created.
4. Launch Aestheticy, add a test music folder, create a playlist or favorite a track, and close Aestheticy cleanly.
5. If you tested the **Open with** option, right-click a supported audio file (`.mp3`, `.flac`, `.m4a`, `.wav`, `.ogg`, `.opus`, `.aac`, `.wma`, `.ape`, `.wv`, `.aiff`, `.dsf`, `.dff`), check **Open with -> Aestheticy**, and verify Aestheticy did **not** become the default handler for audio files.

## How Uninstall Behaves

- Uninstalling via **Settings -> Apps -> Installed apps** (or `unins000.exe` inside `%LOCALAPPDATA%\Programs\Aestheticy`) removes **only** the `{app}` installation directory, the Start Menu / Desktop shortcuts created by the installer, and the optional `HKCU\Software\Classes\Applications\aestheticy.exe` Open With entry (if selected during install).
- The uninstaller **never** deletes Aestheticy's user data (`library.db`, `userdata.db`, settings, equalizer presets, artist translations, lyrics cache, cover cache, logs, or `backups/`) and **never** touches user music folders.
- The uninstall completion dialog explicitly notes that user data was kept and music folders were untouched.
- After uninstalling, verify `%APPDATA%\com.aestheticy\aestheticy\Aestheticy` still exists with `library.db`, `userdata.db`, and `backups\`.

## How the Portable Build Stores Data

The portable archive (`Aestheticy-<version>-portable.zip`) contains the standalone executable and required runtime DLLs so it can run from any extracted folder without running the installer.

**Important:** Aestheticy does **not** currently implement a portable-data mode. Like the installed build, the portable executable uses `path_provider` (`getApplicationSupportDirectory()`), which resolves on Windows to:

```text
%APPDATA%\com.aestheticy\aestheticy\Aestheticy\
```

This means:
- Settings, `library.db`, `userdata.db`, backups, caches, and logs are stored in the current Windows user's `%APPDATA%` profile, **not** inside the extracted portable folder.
- Running the portable build and the installed build under the same Windows user account shares the same library and user data directory.

## Auto-update (manual one-time setup)

In-app update checks remain disabled (`NotConfigured`, zero network calls) until the maintainer completes this one-time setup checklist:

- [ ] **1. Create the public binaries-only releases repository:**
  - Create a **public** GitHub repository named `aestheticy-releases` under your GitHub account (`https://github.com/<OWNER>/aestheticy-releases`).
  - Initialize it with a minimal `README.md` so the repository has a default branch (required before `gh release create` can attach a draft release).
  - Keep this repository binaries-only (release installers, portable zips, `SHA256SUMS.txt`, `latest.json`, and `latest.json.sig`; never source code or secrets).
- [ ] **2. Create a scoped Fine-Grained Personal Access Token (`RELEASES_REPO_TOKEN`):**
  - In GitHub Settings -> Developer settings -> Personal access tokens -> Fine-grained tokens, create a token granted access **only** to `<OWNER>/aestheticy-releases` with permission **Contents: Read and write** (no access to any other repository).
  - Save that token as a GitHub Actions repository secret named `RELEASES_REPO_TOKEN` in the main Aestheticy repository.
  - **Expiry reminder:** GitHub fine-grained PATs expire on a schedule (up to 1 year). Set a calendar reminder to rotate `RELEASES_REPO_TOKEN` before it expires; an expired token will cause the public draft publish step to fail until updated (it will **not** affect the signing key or already-installed apps).
- [ ] **3. Generate the Ed25519 signing keypair:**
  - Run locally in a private terminal (never redirect output into the repo):
    ```powershell
    dart run tool/gen_update_key.dart
    ```
  - Store `PRIVATE_SEED_BASE64` in **two** places:
    1. As a GitHub Actions repository secret named `UPDATE_SIGNING_KEY`.
    2. In an **offline password manager** backup.
  - **Key-loss warning:** Installed builds trust only the committed Ed25519 public key. If `UPDATE_SIGNING_KEY` is lost, already-installed copies of Aestheticy can **never** update automatically again (users must manually install a new build containing a new public key).
  - Never commit, paste, or log `PRIVATE_SEED_BASE64`.
- [ ] **4. Embed the public key and releases owner in the app and commit them:**
  - Paste `PUBLIC_KEY_BASE64` into `kUpdatePublicKeyBase64` in [lib/features/update/update_public_key.dart](../lib/features/update/update_public_key.dart).
  - Set `kUpdateReleasesOwner` to your GitHub username/organization (matching `github.repository_owner`, case-insensitive) in [lib/features/update/update_config.dart](../lib/features/update/update_config.dart).
  - Commit both files before pushing a release tag; CI fails when `HAS_RELEASES_PUBLISH` is `true` if either constant still contains `'REPLACE_ME'` or if `kUpdateReleasesOwner` differs from `github.repository_owner` (note: doc comments mentioning `'REPLACE_ME'` in `update_public_key.dart` are ignored by the guard, though updating them is fine).
- [ ] **5. Run a `workflow_dispatch` dry run first:**
  - Trigger **Actions -> Release Windows -> Run workflow** on `main` and confirm it generates `latest.json`, signs `latest.json.sig`, verifies the signature against the committed public key, validates config, and uploads all five artifacts without publishing.

### Manual local signing and verification (reference)

```powershell
$env:UPDATE_SIGNING_KEY = "<PRIVATE_SEED_BASE64>"
dart run tool/sign_update_manifest.dart path\to\latest.json
Remove-Item Env:UPDATE_SIGNING_KEY

dart run tool/verify_update_manifest.dart path\to\latest.json path\to\latest.json.sig
```

## CI Troubleshooting

### `unzip: command not found` in `Set up Flutter` (`windows-latest`)

- **Symptom:** `subosito/flutter-action@v2` downloads the Flutter SDK archive and fails in bash (`setup.sh`) with `unzip: command not found` (exit code `127`) when the `windows-latest` GitHub runner image omits `unzip`.
- **Fix:** Both [.github/workflows/build-windows.yml](../.github/workflows/build-windows.yml) and [.github/workflows/release-windows.yml](../.github/workflows/release-windows.yml) run `choco install unzip -y --no-progress` (`shell: pwsh`) immediately before the `Set up Flutter` step while keeping `flutter-version: '3.47.9'`, `channel: stable`, and `cache: true` unchanged.
- **Fallback:** If the `choco install unzip` step itself fails on `windows-latest`, switch `runs-on: windows-latest` to `runs-on: windows-2022` in both workflow files.
