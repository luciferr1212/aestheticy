/// Fixed configuration and security limits for Aestheticy in-app updates.
///
/// Pure Dart (no Flutter imports) so CLI tools under `tool/` can share it.
library;

import 'update_public_key.dart';

/// GitHub owner of the public binaries-only releases repository.
///
/// While set to `'REPLACE_ME'`, update checks remain disabled (`NotConfigured`).
const String kUpdateReleasesOwner = 'luciferr1212';

/// Fixed GitHub repository name hosting public release binaries and manifests.
const String kUpdateReleasesRepo = 'aestheticy-releases';

/// Maximum allowed byte length for `latest.json` (64 KiB).
const int kUpdateMaxManifestBytes = 64 * 1024;

/// Maximum allowed byte length for `latest.json.sig` (4 KiB).
const int kUpdateMaxSignatureBytes = 4 * 1024;

/// Maximum allowed byte length for a verified Windows installer (300 MiB).
const int kUpdateMaxInstallerBytes = 314572800;

/// Maximum allowed character length for release notes in the manifest.
const int kUpdateMaxNotesLength = 4000;

/// Supported update manifest schema version.
const int kUpdateSupportedManifestSchema = 1;

/// Returns `true` when the production release owner and public key have both
/// been configured (neither empty nor `'REPLACE_ME'`).
bool get kUpdateConfigured => UpdateConfig.production.isConfigured;

/// Immutable update endpoint and key configuration.
final class UpdateConfig {
  static final RegExp _slugPattern = RegExp(r'^[A-Za-z0-9._-]+$');

  /// GitHub owner or organization name.
  final String owner;

  /// GitHub repository name (normally `aestheticy-releases`).
  final String repo;

  /// Base64-encoded 32-byte Ed25519 public key.
  final String publicKeyBase64;

  /// Creates an [UpdateConfig].
  const UpdateConfig({
    this.owner = kUpdateReleasesOwner,
    this.repo = kUpdateReleasesRepo,
    this.publicKeyBase64 = kUpdatePublicKeyBase64,
  });

  /// Production configuration built from compile-time constants.
  static const UpdateConfig production = UpdateConfig();

  /// Whether updates are enabled and configured with a non-placeholder owner,
  /// repository slug, and public key string.
  bool get isConfigured {
    final trimmedOwner = owner.trim();
    final trimmedRepo = repo.trim();
    final trimmedKey = publicKeyBase64.trim();
    if (trimmedOwner.isEmpty || trimmedOwner == 'REPLACE_ME') return false;
    if (trimmedRepo.isEmpty || trimmedRepo == 'REPLACE_ME') return false;
    if (trimmedKey.isEmpty || trimmedKey == 'REPLACE_ME') return false;
    if (!_slugPattern.hasMatch(trimmedOwner)) return false;
    if (!_slugPattern.hasMatch(trimmedRepo)) return false;
    return true;
  }

  /// Fixed HTTPS URL for the signed latest manifest.
  Uri get manifestUri => Uri.https(
        'github.com',
        '/$owner/$repo/releases/latest/download/latest.json',
      );

  /// Fixed HTTPS URL for the detached base64 Ed25519 signature over the exact
  /// raw bytes of `latest.json`.
  Uri get signatureUri => Uri.https(
        'github.com',
        '/$owner/$repo/releases/latest/download/latest.json.sig',
      );

  /// Required URL prefix for installer downloads.
  String get installerUrlPrefix =>
      'https://github.com/$owner/$repo/releases/download/';

  /// Required URL prefix for GitHub release pages.
  String get releasePageUrlPrefix =>
      'https://github.com/$owner/$repo/releases/';
}
