/// Strict update manifest model and parser (pure Dart).
///
/// Always verify the detached Ed25519 signature over the exact raw bytes via
/// [UpdateVerifier] BEFORE calling [UpdateManifest.parseBytes].
library;

import 'dart:convert';
import 'dart:typed_data';

import 'app_version_value.dart';
import 'update_config.dart';

/// Optional lightweight logger callback used by pure-Dart update modules.
typedef UpdateWarningCallback = void Function(
  String message, [
  Object? error,
  StackTrace? stackTrace,
]);

/// Verified Windows installer metadata inside an [UpdateManifest].
final class UpdateInstallerInfo {
  /// Strict allowlisted GitHub Releases HTTPS URL.
  final Uri url;

  /// Expected lowercase 64-character hexadecimal SHA-256 digest.
  final String sha256;

  /// Exact expected byte length (`1..314572800`).
  final int size;

  /// Creates an [UpdateInstallerInfo].
  const UpdateInstallerInfo({
    required this.url,
    required this.sha256,
    required this.size,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdateInstallerInfo &&
          url == other.url &&
          sha256 == other.sha256 &&
          size == other.size;

  @override
  int get hashCode => Object.hash(url, sha256, size);
}

/// Parsed, schema-validated update manifest.
final class UpdateManifest {
  static final RegExp _semanticVersionPattern = RegExp(r'^\d+\.\d+\.\d+$');
  static final RegExp _sha256HexLowerPattern = RegExp(r'^[0-9a-f]{64}$');

  /// Manifest schema version (always `1` for supported manifests).
  final int schema;

  /// Semantic version string (`major.minor.patch`).
  final String version;

  /// Monotonic integer build number.
  final int build;

  /// Combined comparable [AppVersion] (`version` + `build`).
  final AppVersion appVersion;

  /// Release timestamp parsed from ISO-8601 `releasedAt`.
  final DateTime releasedAt;

  /// Plain-text or Markdown release notes (capped at 4000 chars).
  final String notes;

  /// HTTPS GitHub release page URL (used for portable/dev builds).
  final Uri pageUrl;

  /// Verified installer artifact metadata.
  final UpdateInstallerInfo installer;

  /// Creates an [UpdateManifest].
  const UpdateManifest({
    required this.schema,
    required this.version,
    required this.build,
    required this.appVersion,
    required this.releasedAt,
    required this.notes,
    required this.pageUrl,
    required this.installer,
  });

  /// Returns `true` only when this release is strictly newer than [current]
  /// (anti-rollback: never offers the same version or a downgrade).
  bool isNewerThan(AppVersion current) => appVersion > current;

  /// Strictly parses UTF-8 JSON bytes into a [ManifestParseResult].
  ///
  /// Unknown extra JSON fields are ignored. If `schema != 1`, returns
  /// [ManifestUnsupportedSchema] (which callers treat as "no update" + log).
  static ManifestParseResult parseBytes(
    Uint8List rawBytes, {
    required UpdateConfig config,
    int maxBytes = kUpdateMaxManifestBytes,
    UpdateWarningCallback? onError,
  }) {
    if (rawBytes.isEmpty) {
      return const ManifestInvalid('Manifest is empty');
    }
    if (rawBytes.length > maxBytes) {
      return ManifestInvalid(
        'Manifest size ${rawBytes.length} exceeds $maxBytes byte limit',
      );
    }

    final String jsonText;
    try {
      jsonText = utf8.decode(rawBytes, allowMalformed: false);
    } on FormatException catch (e, st) {
      onError?.call('Manifest is not valid UTF-8', e, st);
      return const ManifestInvalid('Manifest is not valid UTF-8');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e, st) {
      onError?.call('Manifest is not valid JSON', e, st);
      return const ManifestInvalid('Manifest is not valid JSON');
    }

    if (decoded is! Map<Object?, Object?>) {
      return const ManifestInvalid('Manifest root must be a JSON object');
    }

    // Strict integer check (in Dart VM, int and double are distinct types).
    final rawSchema = decoded['schema'];
    if (rawSchema is! int) {
      return const ManifestInvalid('Field "schema" must be an integer');
    }
    if (rawSchema != kUpdateSupportedManifestSchema) {
      return ManifestUnsupportedSchema(rawSchema);
    }

    final rawVersion = decoded['version'];
    if (rawVersion is! String || !_semanticVersionPattern.hasMatch(rawVersion)) {
      return const ManifestInvalid(
        'Field "version" must be a semantic version string (major.minor.patch)',
      );
    }

    final rawBuild = decoded['build'];
    if (rawBuild is! int || rawBuild < 0) {
      return const ManifestInvalid(
        'Field "build" must be a non-negative integer',
      );
    }

    final appVersion = AppVersion.tryParseParts(rawVersion, '$rawBuild');
    if (appVersion == null) {
      return const ManifestInvalid('Failed constructing AppVersion');
    }

    final rawReleasedAt = decoded['releasedAt'];
    if (rawReleasedAt is! String || rawReleasedAt.trim().isEmpty) {
      return const ManifestInvalid(
        'Field "releasedAt" must be a non-empty ISO-8601 string',
      );
    }
    final releasedAt = DateTime.tryParse(rawReleasedAt);
    if (releasedAt == null) {
      return const ManifestInvalid(
        'Field "releasedAt" is not a valid ISO-8601 timestamp',
      );
    }

    final rawNotes = decoded['notes'];
    if (rawNotes is! String) {
      return const ManifestInvalid('Field "notes" must be a string');
    }
    if (rawNotes.length > kUpdateMaxNotesLength) {
      return const ManifestInvalid(
        'Field "notes" exceeds $kUpdateMaxNotesLength character limit',
      );
    }

    final rawPageUrl = decoded['pageUrl'];
    final pageUri = _parseAllowlistedGitHubUrl(
      rawPageUrl,
      requiredPrefix: config.releasePageUrlPrefix,
      requiredPathPrefix: '/${config.owner}/${config.repo}/releases/',
      fieldName: 'pageUrl',
    );
    if (pageUri == null) {
      return ManifestInvalid(
        'Field "pageUrl" must be an allowlisted HTTPS URL starting with '
        '${config.releasePageUrlPrefix}',
      );
    }

    final rawInstaller = decoded['installer'];
    if (rawInstaller is! Map<Object?, Object?>) {
      return const ManifestInvalid('Field "installer" must be a JSON object');
    }

    final installerUri = _parseAllowlistedGitHubUrl(
      rawInstaller['url'],
      requiredPrefix: config.installerUrlPrefix,
      requiredPathPrefix: '/${config.owner}/${config.repo}/releases/download/',
      fieldName: 'installer.url',
    );
    if (installerUri == null) {
      return ManifestInvalid(
        'Field "installer.url" must be an allowlisted HTTPS URL starting with '
        '${config.installerUrlPrefix}',
      );
    }

    final rawSha256 = rawInstaller['sha256'];
    if (rawSha256 is! String || !_sha256HexLowerPattern.hasMatch(rawSha256)) {
      return const ManifestInvalid(
        'Field "installer.sha256" must be 64 lowercase hexadecimal characters',
      );
    }

    final rawSize = rawInstaller['size'];
    if (rawSize is! int ||
        rawSize < 1 ||
        rawSize > kUpdateMaxInstallerBytes) {
      return const ManifestInvalid(
        'Field "installer.size" must be an integer in 1..314572800',
      );
    }

    return ManifestParsed(
      UpdateManifest(
        schema: rawSchema,
        version: rawVersion,
        build: rawBuild,
        appVersion: appVersion,
        releasedAt: releasedAt,
        notes: rawNotes,
        pageUrl: pageUri,
        installer: UpdateInstallerInfo(
          url: installerUri,
          sha256: rawSha256,
          size: rawSize,
        ),
      ),
    );
  }

  static Uri? _parseAllowlistedGitHubUrl(
    Object? raw, {
    required String requiredPrefix,
    required String requiredPathPrefix,
    required String fieldName,
  }) {
    if (raw is! String || raw.isEmpty) return null;
    // Reject whitespace, control characters, backslashes, or traversal syntax.
    if (raw.contains(RegExp(r'[\s\\]'))) return null;
    if (!raw.startsWith(requiredPrefix)) return null;

    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.scheme != 'https') return null;
    if (uri.host.toLowerCase() != 'github.com') return null;
    if (uri.hasPort && uri.port != 443) return null;
    if (uri.userInfo.isNotEmpty) return null;
    if (uri.hasFragment || uri.hasQuery) return null;
    // Reject dot-segment traversal before and after normalization.
    if (raw.contains('/..') || raw.contains('../') || raw.contains('/./')) {
      return null;
    }
    if (uri.pathSegments.any((s) => s.isEmpty || s == '.' || s == '..')) {
      return null;
    }
    if (!uri.path.startsWith(requiredPathPrefix)) return null;
    if (uri.path.length <= requiredPathPrefix.length) return null;
    return uri;
  }
}

/// Sealed result of parsing a signature-verified manifest payload.
sealed class ManifestParseResult {
  const ManifestParseResult();
}

/// Manifest is valid and uses the supported schema version (`1`).
final class ManifestParsed extends ManifestParseResult {
  /// Parsed manifest.
  final UpdateManifest manifest;

  /// Creates a [ManifestParsed].
  const ManifestParsed(this.manifest);
}

/// Manifest has an unsupported schema version (`schema != 1`); treat as no update.
final class ManifestUnsupportedSchema extends ManifestParseResult {
  /// Encountered schema integer.
  final int schema;

  /// Creates a [ManifestUnsupportedSchema].
  const ManifestUnsupportedSchema(this.schema);
}

/// Manifest failed strict schema or security validation.
final class ManifestInvalid extends ManifestParseResult {
  /// Diagnostic reason (for logs/tests; never trust raw remote text in UI).
  final String reason;

  /// Creates a [ManifestInvalid].
  const ManifestInvalid(this.reason);
}
