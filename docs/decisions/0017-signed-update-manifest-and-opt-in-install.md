# ADR 0017: Signed Update Manifest, Verified Download, and Opt-In Install

- **Status:** Accepted
- **Date:** 2026-12-19
- **Task:** REL2a

## Context

Aestheticy distributes Windows releases via an Inno Setup per-user installer (`Aestheticy-Setup-<version>.exe`) and a portable zip archive (`Aestheticy-<version>-portable.zip`) as established in [ADR 0010](0010-windows-installer-and-release-workflow.md). Users benefit from learning when a new release is available and applying verified upgrades without leaving the app, but auto-update pipelines are a high-value security target. We need an update architecture that:
1. Never downloads or installs code silently without explicit user confirmation.
2. Protects users even if the public GitHub Releases host or repository account is compromised.
3. Prevents rollback attacks to older, potentially vulnerable releases.
4. Enforces strict HTTPS, host allowlists, redirect validation, and byte caps.
5. Leaves user data (`library.db`, `userdata.db`, settings, backups) and user audio files completely safe during upgrades.
6. Remains completely disabled (`NotConfigured`, zero network calls) until the maintainer explicitly configures the releases repository owner and embedded Ed25519 public key.

## Decisions

### 1. Signed Manifest & Separation of Trust (Threat Model)
- Updates are published to a dedicated public binaries-only GitHub repository: `https://github.com/<OWNER>/aestheticy-releases`.
- Two small artifacts are fetched during checks:
  - `latest.json` (UTF-8 JSON, schema v1, capped at 64 KiB).
  - `latest.json.sig` (base64-encoded 64-byte Ed25519 signature over the **exact raw bytes** of `latest.json`, capped at 4 KiB).
- The app embeds the corresponding 32-byte Ed25519 public key in `lib/features/update/update_public_key.dart` (`kUpdatePublicKeyBase64`). The private signing seed never enters the repository, logs, test fixtures, or documentation; it lives only in the maintainer's offline password manager and the CI secret `UPDATE_SIGNING_KEY`.
- **Signature-before-parse:** `UpdateVerifier` (`cryptography` 2.9.0, pure Dart) verifies the Ed25519 signature over the exact raw bytes **before** running UTF-8 decoding or JSON parsing. Any tampered byte, wrong key, malformed/wrong-length signature, or oversized payload is rejected immediately.
- **Threat model:** Compromising the GitHub repository, release CDN, or `RELEASES_REPO_TOKEN` alone **cannot** push a malicious update to installed clients because an attacker cannot forge a valid Ed25519 signature over a modified `latest.json` (or substitute an installer binary whose SHA-256 differs from the signed manifest).

### 2. Strict Manifest Validation & Anti-Rollback Protection
- `UpdateManifest.parseBytes` enforces strict field types, `notes` length <= 4,000 chars, lowercase 64-hex `sha256`, exact installer size in `1..314572800` (300 MiB), and allowlisted `https://github.com/<OWNER>/aestheticy-releases/releases/download/` installer URLs (rejecting non-HTTPS, other hosts/repos, path traversal `..`, queries, and fragments). Unknown extra JSON fields are ignored for forward compatibility.
- Unsupported manifest schemas (`schema != 1`) are logged and treated safely as "no update".
- **Anti-rollback:** An update is offered **only** when the manifest's `AppVersion` (`major.minor.patch`, then `build`) is strictly greater than the running application's version (`PackageInfoAppVersionProvider` reading embedded Windows exe version resources via `package_info_plus` 10.2.2, with `--dart-define=APP_VERSION` fallback). Same-version and downgrade manifests are never offered.

### 3. Hardened HTTPS-Only Transport (`HttpUpdateTransport`)
- Uses `dart:io` `HttpClient` with `autoUncompress = false`, connection timeout 10 s, idle timeout 20 s, `User-Agent: Aestheticy/<version>`, and zero cookies, credentials, or user identifiers.
- Redirects are followed **manually** (max 5 hops) with redirect-loop detection. Every hop URI is validated **before** connecting: HTTPS on port 443 only, no userinfo, and host strictly in `{github.com, objects.githubusercontent.com, release-assets.githubusercontent.com, *.githubusercontent.com}`.
- Streaming byte caps are enforced on every chunk (64 KiB manifest, exact manifest size <= 300 MiB installer). Downloads write to `<dest>.part` inside `<support>/Aestheticy/updates/`, deleting partial files immediately on cap breach, length mismatch, network error, or user cancellation, and renaming to `<dest>` only after the exact byte length matches.

### 4. Opt-In Orchestration, Portable Detection & Detached Install After Clean Shutdown
- `UpdateService` (`ChangeNotifier`) runs `maybeAutoCheck()` post-first-frame after a ~20 s delay (injectable for tests), cleans leftover files strictly inside `<support>/Aestheticy/updates/`, and checks silently at most once per 24 hours (`SettingsStore` v8 fields: `updateAutoCheckEnabled`, `updateLastCheckMs`, `updateSkippedVersion`). Auto-check failures are logged and never interrupt the user; skipped versions are suppressed from future auto-check notices while newer versions still appear.
- Safe Read-Only mode (`UserDataAccessMode.safeReadOnly`) does not block update checks or downloads.
- **Installed vs. portable detection:** `isInstalledBuild` checks whether `unins000.exe` exists beside `Platform.resolvedExecutable` (via an injectable resolver). Portable and development builds still see available updates and release notes, but cannot run in-place installation and instead receive an **Open download page** button opening `pageUrl` via `WindowsUrlOpener` (`rundll32.exe url.dll,FileProtocolHandler`, HTTPS-only, no `cmd.exe`).
- **Why detached install after clean shutdown:** Replacing running Windows executables/DLLs (`aestheticy.exe`, `flutter_windows.dll`, `mpv_audio_kit.dll`, `sqlite3.dll`) while SQLite WAL files and `instance.lock` are held risks locked-file install failures or corrupt session/history flushes. After the user confirms `"Playback will stop and Aestheticy will restart"` (Cancel default focus):
  1. `UpdateService.installAndRestart()` re-verifies path containment inside `updates/`, exact file size, and full SHA-256 right before shutdown (aborting and removing the file on any mismatch).
  2. Runs `AppShutdownCoordinator.shutdown()` FIRST (stopping playback, flushing `PlayRecorder` & `SessionSaver`, disposing `AudioEngine`, checkpointing & closing `library.db` + `userdata.db`, releasing `instance.lock`, and flushing `AppLogger`).
  3. Starts the verified installer **detached** (`ProcessStartMode.detached`) via `WindowsUpdateInstallLauncher` with exact arguments:
     `/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /RELAUNCH=1`.
  4. Calls `exit(0)` only after the detached process starts successfully.

### 5. Launch-Failure Trade-Off (Post-Shutdown Error Handling)
- Because `AppShutdownCoordinator.shutdown()` intentionally closes SQLite connections, disposes the audio engine, and releases the single-instance lock *before* launching the installer, the application cannot be safely re-initialized in-process if `Process.start` fails (e.g., due to antivirus quarantine or OS policy blocking execution).
- **Trade-off chosen:** Launch occurs **after** clean shutdown and **before** `exit(0)`. If `launchDetached` throws, `UpdateService` logs the failure, transitions to `UpdateStateError(code: installLaunchFailed, fatalRestartRequired: true)`, and **does not exit**, allowing the UI to display a calm fatal-style notice instructing the user to restart Aestheticy manually. Launching *before* shutdown would risk file/DB lock races if the installer starts closing files too early, whereas exiting silently on launch failure would leave the user wondering why Aestheticy vanished without updating.

### 6. Key-Loss Consequence & CLI Tooling
- Pure-Dart CLI scripts under `tool/` (`gen_update_key.dart`, `sign_update_manifest.dart`, `verify_update_manifest.dart`) share `lib/features/update/` logic via package imports so they run directly with `dart run`.
- **Key-loss consequence:** Installed clients trust only the Ed25519 public key compiled into their binary (`kUpdatePublicKeyBase64`). If the maintainer loses `UPDATE_SIGNING_KEY`, no future manifest can be validly signed for already-installed versions—existing users will never receive automatic updates again and must manually download and run a new installer containing a newly generated public key. Storing the private seed in an offline password manager alongside the GitHub Actions secret is therefore mandatory.

## Consequences
- Added pinned dependencies `cryptography: 2.9.0` (Apache 2.0, pure Dart) and `package_info_plus: 10.2.2` (BSD 3-Clause), documented in `THIRD_PARTY_LICENSES`.
- Bumped `SettingsStore` schema from v7 to v8 (`updateAutoCheckEnabled`, `updateLastCheckMs`, `updateSkippedVersion`) preserving unknown JSON keys.
- Replaced the hard-coded `'1.0.0'` diagnostic report version default with the live `AppVersionProvider` value.
- While `kUpdateReleasesOwner == 'REPLACE_ME'` or `kUpdatePublicKeyBase64 == 'REPLACE_ME'`, the feature remains safely dormant (`NotConfigured`) with zero network activity.
