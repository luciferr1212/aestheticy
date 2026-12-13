# Releasing Aestheticy for Windows

This document explains how Aestheticy Windows releases are built, packaged, and verified using [release-windows.yml](../.github/workflows/release-windows.yml) and [aestheticy.iss](../installer/aestheticy.iss).

## Release Packaging Overview

Every release produces three assets:

- `Aestheticy-Setup-<version>.exe` — Per-user Windows x64 Inno Setup installer (`PrivilegesRequired=lowest`, installs to `%LOCALAPPDATA%\Programs\Aestheticy`).
- `Aestheticy-<version>-portable.zip` — Portable folder archive (`Aestheticy-<version>-portable\`) containing `aestheticy.exe`, Flutter/plugin binaries, and app-local VC++ runtime DLLs.
- `SHA256SUMS.txt` — SHA-256 checksums for the installer and portable archive.

Fixed installer identity:

- **AppId GUID:** `{93B57A42-31F4-4869-8223-6B14D2241710}` (must remain unchanged across releases so upgrades replace in place).
- **Executable:** `aestheticy.exe` (`BINARY_NAME` in `windows/CMakeLists.txt`).
- **VC++ Runtime:** `vcruntime140.dll`, `vcruntime140_1.dll`, and `msvcp140.dll` are copied app-local next to `aestheticy.exe` if not already present in the Flutter release bundle, so users do not need to install a separate VC++ Redistributable.
- **Code Signing:** Not yet enabled. `release-windows.yml` includes a guarded TODO placeholder step that activates only when `WINDOWS_SIGN_PFX` and `WINDOWS_SIGN_PASSWORD` secrets are configured. Until signing is implemented, Windows Defender SmartScreen may warn on first run.

## How to Cut a Release

1. **Ensure `main` is green:** Verify `flutter analyze`, `flutter test`, and the normal CI workflow (`.github/workflows/build-windows.yml`) pass.
2. **Bump the version in `pubspec.yaml`:** Update `version:` (for example, `0.2.0+1` or `0.2.0`), update `CHANGELOG.md` / docs if appropriate, and commit your changes.
   - The workflow strips any `+<build>` suffix when matching semantic version tags (for example, `pubspec.yaml` `0.2.0+1` matches tag `v0.2.0`, and `0.2.0` matches `v0.2.0`). If the tag without `v` does not match, the workflow fails before building.
3. **Create and push the version tag:**
   ```powershell
   git tag v0.2.0
   git push origin v0.2.0
   ```
4. **Monitor the `Release Windows` workflow:** Pushing `v*` triggers `.github/workflows/release-windows.yml`, which runs `flutter pub get`, `flutter analyze`, `flutter test`, builds `flutter build windows --release`, deploys VC++ runtime DLLs, packages the portable zip, compiles the Inno Setup installer, computes `SHA256SUMS.txt`, uploads workflow artifacts, and creates a **draft** GitHub Release.
5. **Check and publish the draft release:**
   - Open **Releases** on GitHub and inspect the draft release for `v0.2.0`.
   - Verify all three files (`Aestheticy-Setup-0.2.0.exe`, `Aestheticy-0.2.0-portable.zip`, `SHA256SUMS.txt`) are attached and test them locally (see below) before clicking **Publish release**.

### Dry-Run Without Creating a Release

You can run **Actions -> Release Windows -> Run workflow** (`workflow_dispatch`) on any branch. It executes the full build and packages the installer, portable zip, and `SHA256SUMS.txt` using the version in `pubspec.yaml` as workflow artifacts without creating a GitHub Release.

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

## CI Troubleshooting

### `unzip: command not found` in `Set up Flutter` (`windows-latest`)

- **Symptom:** `subosito/flutter-action@v2` downloads the Flutter SDK archive and fails in bash (`setup.sh`) with `unzip: command not found` (exit code `127`) when the `windows-latest` GitHub runner image omits `unzip`.
- **Fix:** Both [.github/workflows/build-windows.yml](../.github/workflows/build-windows.yml) and [.github/workflows/release-windows.yml](../.github/workflows/release-windows.yml) run `choco install unzip -y --no-progress` (`shell: pwsh`) immediately before the `Set up Flutter` step while keeping `flutter-version: '3.47.9'`, `channel: stable`, and `cache: true` unchanged.
- **Fallback:** If the `choco install unzip` step itself fails on `windows-latest`, switch `runs-on: windows-latest` to `runs-on: windows-2022` in both workflow files.
