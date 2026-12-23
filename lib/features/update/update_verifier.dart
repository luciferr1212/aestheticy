/// Pure-Dart Ed25519 manifest signature verifier and signing helpers.
///
/// Verifies detached Ed25519 signatures over the EXACT raw manifest bytes
/// BEFORE any JSON parsing occurs.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'update_config.dart';
import 'update_manifest.dart';

/// Exact byte length of an Ed25519 public key.
const int kEd25519PublicKeyLength = 32;

/// Exact byte length of an Ed25519 private seed.
const int kEd25519PrivateSeedLength = 32;

/// Exact byte length of an Ed25519 signature.
const int kEd25519SignatureLength = 64;

/// Failure categories for manifest verification and parsing.
enum UpdateVerificationFailureKind {
  oversized,
  invalidPublicKey,
  invalidSignature,
  signatureMismatch,
  invalidManifest,
}

/// Result of raw-bytes Ed25519 signature verification.
final class SignatureVerificationResult {
  /// Whether the Ed25519 signature matched the exact raw bytes.
  final bool isValid;

  /// Failure classification when [isValid] is `false`.
  final UpdateVerificationFailureKind? failureKind;

  /// Diagnostic reason when [isValid] is `false`.
  final String? reason;

  const SignatureVerificationResult._({
    required this.isValid,
    this.failureKind,
    this.reason,
  });

  /// Successful verification.
  const SignatureVerificationResult.valid() : this._(isValid: true);

  /// Failed verification.
  const SignatureVerificationResult.invalid(
    UpdateVerificationFailureKind kind,
    String reason,
  ) : this._(isValid: false, failureKind: kind, reason: reason);
}

/// Sealed result of verifying raw bytes and then strictly parsing the manifest.
sealed class VerifiedManifestResult {
  const VerifiedManifestResult();
}

/// Signature verified and schema v1 manifest parsed cleanly.
final class VerifiedManifestOk extends VerifiedManifestResult {
  /// Verified manifest.
  final UpdateManifest manifest;

  /// Creates a [VerifiedManifestOk].
  const VerifiedManifestOk(this.manifest);
}

/// Signature verified, but `schema != 1` (treat as "no update" + log).
final class VerifiedManifestUnsupportedSchema extends VerifiedManifestResult {
  /// Unsupported schema version integer.
  final int schema;

  /// Creates a [VerifiedManifestUnsupportedSchema].
  const VerifiedManifestUnsupportedSchema(this.schema);
}

/// Signature verification or strict manifest parsing failed.
final class VerifiedManifestFailed extends VerifiedManifestResult {
  /// Failure classification.
  final UpdateVerificationFailureKind kind;

  /// Diagnostic reason.
  final String reason;

  /// Creates a [VerifiedManifestFailed].
  const VerifiedManifestFailed(this.kind, this.reason);
}

/// Generated Ed25519 keypair represented as base64 strings.
final class GeneratedUpdateKeyPair {
  /// Base64-encoded 32-byte Ed25519 public key.
  final String publicKeyBase64;

  /// Base64-encoded 32-byte Ed25519 private seed.
  final String privateSeedBase64;

  /// Creates a [GeneratedUpdateKeyPair].
  const GeneratedUpdateKeyPair({
    required this.publicKeyBase64,
    required this.privateSeedBase64,
  });
}

/// Ed25519 verifier and pure-Dart signing helper for update manifests.
class UpdateVerifier {
  static final RegExp _strictBase64Pattern = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');

  final Ed25519 _ed25519;

  /// Creates an [UpdateVerifier].
  UpdateVerifier({Ed25519? algorithm}) : _ed25519 = algorithm ?? Ed25519();

  /// Decodes a strict base64 string and requires exact [expectedLength] bytes.
  ///
  /// Surrounding whitespace/newlines are trimmed, but embedded whitespace or
  /// non-base64 characters are rejected.
  static Uint8List? decodeBase64ExactLength(
    String raw,
    int expectedLength, {
    UpdateWarningCallback? onError,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length % 4 != 0) return null;
    if (!_strictBase64Pattern.hasMatch(trimmed)) return null;

    final Uint8List bytes;
    try {
      bytes = base64.decode(trimmed);
    } on FormatException catch (e, st) {
      onError?.call('Invalid base64 encoding', e, st);
      return null;
    }
    if (bytes.length != expectedLength) return null;
    return bytes;
  }

  /// Verifies the detached Ed25519 [signatureBase64] over the EXACT raw
  /// [manifestBytes] using [publicKeyBase64].
  Future<SignatureVerificationResult> verifyRawBytes({
    required Uint8List manifestBytes,
    required String signatureBase64,
    required String publicKeyBase64,
    int maxManifestBytes = kUpdateMaxManifestBytes,
    UpdateWarningCallback? onError,
  }) async {
    if (manifestBytes.isEmpty) {
      return const SignatureVerificationResult.invalid(
        UpdateVerificationFailureKind.invalidManifest,
        'Manifest payload is empty',
      );
    }
    if (manifestBytes.length > maxManifestBytes) {
      return SignatureVerificationResult.invalid(
        UpdateVerificationFailureKind.oversized,
        'Manifest size ${manifestBytes.length} exceeds $maxManifestBytes byte limit',
      );
    }

    final pubKeyBytes = decodeBase64ExactLength(
      publicKeyBase64,
      kEd25519PublicKeyLength,
      onError: onError,
    );
    if (pubKeyBytes == null) {
      return const SignatureVerificationResult.invalid(
        UpdateVerificationFailureKind.invalidPublicKey,
        'Public key must be valid base64 decoding to exactly 32 bytes',
      );
    }

    final sigBytes = decodeBase64ExactLength(
      signatureBase64,
      kEd25519SignatureLength,
      onError: onError,
    );
    if (sigBytes == null) {
      return const SignatureVerificationResult.invalid(
        UpdateVerificationFailureKind.invalidSignature,
        'Signature must be valid base64 decoding to exactly 64 bytes',
      );
    }

    try {
      final signature = Signature(
        sigBytes,
        publicKey: SimplePublicKey(pubKeyBytes, type: KeyPairType.ed25519),
      );
      final ok = await _ed25519.verify(manifestBytes, signature: signature);
      if (!ok) {
        return const SignatureVerificationResult.invalid(
          UpdateVerificationFailureKind.signatureMismatch,
          'Ed25519 signature verification failed',
        );
      }
      return const SignatureVerificationResult.valid();
    } catch (e, st) {
      onError?.call('Ed25519 verification threw an error', e, st);
      return const SignatureVerificationResult.invalid(
        UpdateVerificationFailureKind.signatureMismatch,
        'Ed25519 signature verification failed',
      );
    }
  }

  /// Verifies the Ed25519 signature over [manifestBytes] FIRST, and ONLY if
  /// verification succeeds parses and validates the JSON manifest against
  /// [config].
  Future<VerifiedManifestResult> verifyAndParse({
    required Uint8List manifestBytes,
    required String signatureBase64,
    required UpdateConfig config,
    int maxManifestBytes = kUpdateMaxManifestBytes,
    UpdateWarningCallback? onError,
  }) async {
    final sigResult = await verifyRawBytes(
      manifestBytes: manifestBytes,
      signatureBase64: signatureBase64,
      publicKeyBase64: config.publicKeyBase64,
      maxManifestBytes: maxManifestBytes,
      onError: onError,
    );
    if (!sigResult.isValid) {
      return VerifiedManifestFailed(
        sigResult.failureKind ?? UpdateVerificationFailureKind.signatureMismatch,
        sigResult.reason ?? 'Signature verification failed',
      );
    }

    final parseResult = UpdateManifest.parseBytes(
      manifestBytes,
      config: config,
      maxBytes: maxManifestBytes,
      onError: onError,
    );
    return switch (parseResult) {
      ManifestParsed(:final manifest) => VerifiedManifestOk(manifest),
      ManifestUnsupportedSchema(:final schema) =>
        VerifiedManifestUnsupportedSchema(schema),
      ManifestInvalid(:final reason) => VerifiedManifestFailed(
          UpdateVerificationFailureKind.invalidManifest,
          reason,
        ),
    };
  }

  /// Generates a fresh Ed25519 keypair using a cryptographically secure RNG.
  ///
  /// Never persists or logs the returned private seed.
  Future<GeneratedUpdateKeyPair> generateKeyPair({Random? secureRandom}) async {
    final rng = secureRandom ?? Random.secure();
    final seed = Uint8List(kEd25519PrivateSeedLength);
    for (var i = 0; i < seed.length; i++) {
      seed[i] = rng.nextInt(256);
    }
    final keyPair = await _ed25519.newKeyPairFromSeed(seed);
    final publicKey = await keyPair.extractPublicKey();
    final publicBytes = Uint8List.fromList(publicKey.bytes);
    if (publicBytes.length != kEd25519PublicKeyLength) {
      throw StateError(
        'Unexpected Ed25519 public key length: ${publicBytes.length}',
      );
    }
    return GeneratedUpdateKeyPair(
      publicKeyBase64: base64.encode(publicBytes),
      privateSeedBase64: base64.encode(seed),
    );
  }

  /// Signs the exact raw [manifestBytes] with a base64-encoded 32-byte Ed25519
  /// [privateSeedBase64] and returns the base64-encoded 64-byte signature.
  Future<String> signRawBytes({
    required Uint8List manifestBytes,
    required String privateSeedBase64,
  }) async {
    final seed = decodeBase64ExactLength(
      privateSeedBase64,
      kEd25519PrivateSeedLength,
    );
    if (seed == null) {
      throw const FormatException(
        'Private seed must be valid base64 decoding to exactly 32 bytes',
      );
    }
    final keyPair = await _ed25519.newKeyPairFromSeed(seed);
    final signature = await _ed25519.sign(manifestBytes, keyPair: keyPair);
    if (signature.bytes.length != kEd25519SignatureLength) {
      throw StateError(
        'Unexpected Ed25519 signature length: ${signature.bytes.length}',
      );
    }
    return base64.encode(signature.bytes);
  }
}
