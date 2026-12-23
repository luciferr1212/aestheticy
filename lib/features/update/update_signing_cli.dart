/// Pure-Dart CLI logic shared by `tool/gen_update_key.dart`,
/// `tool/sign_update_manifest.dart`, and `tool/verify_update_manifest.dart`.
///
/// Kept free of Flutter imports so all tools run directly via `dart run`.
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'update_manifest.dart';
import 'update_public_key.dart';
import 'update_verifier.dart';

/// Environment variable supplying the base64-encoded 32-byte Ed25519 private
/// seed to `tool/sign_update_manifest.dart`. Never read from argv, never echo.
const String kUpdateSigningKeyEnvVar = 'UPDATE_SIGNING_KEY';

/// Generates a fresh Ed25519 keypair using a CSPRNG and prints ONLY to
/// [stdoutSink] with a boxed operational warning. Never writes any file.
Future<int> runGenUpdateKey({
  required StringSink stdoutSink,
  UpdateVerifier? verifier,
  Random? secureRandom,
}) async {
  final effectiveVerifier = verifier ?? UpdateVerifier();
  final keyPair = await effectiveVerifier.generateKeyPair(
    secureRandom: secureRandom,
  );

  stdoutSink.writeln(
    '==============================================================================',
  );
  stdoutSink.writeln(
    '| WARNING: SENSITIVE SIGNING KEY MATERIAL                                    |',
  );
  stdoutSink.writeln(
    '| - NEVER commit the PRIVATE seed to git or paste it into issues/chats/logs. |',
  );
  stdoutSink.writeln(
    '| - Do NOT redirect this output into a file inside the repository.           |',
  );
  stdoutSink.writeln(
    '| - Store PRIVATE_SEED_BASE64 in GitHub secret UPDATE_SIGNING_KEY AND in an  |',
  );
  stdoutSink.writeln(
    '|   offline password manager.                                                |',
  );
  stdoutSink.writeln(
    '| - If you lose the private seed, already-installed apps can NEVER update    |',
  );
  stdoutSink.writeln(
    '|   automatically again.                                                     |',
  );
  stdoutSink.writeln(
    '==============================================================================',
  );
  stdoutSink.writeln('PUBLIC_KEY_BASE64: ${keyPair.publicKeyBase64}');
  stdoutSink.writeln('PRIVATE_SEED_BASE64: ${keyPair.privateSeedBase64}');
  return 0;
}

/// Signs `<manifest.json>` using the 32-byte base64 Ed25519 private seed from
/// `environment['UPDATE_SIGNING_KEY']` and writes `<manifest.json>.sig`.
///
/// Never accepts keys via [args] and never echoes the secret value.
Future<int> runSignUpdateManifest(
  List<String> args, {
  required Map<String, String> environment,
  required StringSink stdoutSink,
  required StringSink stderrSink,
  UpdateVerifier? verifier,
  UpdateWarningCallback? onError,
}) async {
  if (args.length != 1 || args.first.trim().isEmpty) {
    stderrSink.writeln(
      'Usage: dart run tool/sign_update_manifest.dart <manifest.json>',
    );
    stderrSink.writeln(
      'Provide the base64 32-byte Ed25519 private seed in env var '
      '$kUpdateSigningKeyEnvVar (never as a CLI argument).',
    );
    return 2;
  }

  final rawSeed = environment[kUpdateSigningKeyEnvVar];
  if (rawSeed == null || rawSeed.trim().isEmpty) {
    stderrSink.writeln(
      'Error: environment variable $kUpdateSigningKeyEnvVar is missing or empty.',
    );
    return 2;
  }

  final decodedSeed = UpdateVerifier.decodeBase64ExactLength(
    rawSeed,
    kEd25519PrivateSeedLength,
    onError: onError,
  );
  if (decodedSeed == null) {
    stderrSink.writeln(
      'Error: $kUpdateSigningKeyEnvVar must be valid base64 decoding to '
      'exactly $kEd25519PrivateSeedLength bytes.',
    );
    return 2;
  }

  final manifestPath = args.first;
  final manifestFile = File(manifestPath);
  if (!manifestFile.existsSync()) {
    stderrSink.writeln('Error: manifest file not found: $manifestPath');
    return 1;
  }

  final Uint8List manifestBytes;
  try {
    manifestBytes = await manifestFile.readAsBytes();
  } catch (e, st) {
    onError?.call('Failed reading manifest file for signing', e, st);
    stderrSink.writeln('Error: failed reading manifest file: $manifestPath');
    return 1;
  }

  final effectiveVerifier = verifier ?? UpdateVerifier();
  final String signatureBase64;
  try {
    signatureBase64 = await effectiveVerifier.signRawBytes(
      manifestBytes: manifestBytes,
      privateSeedBase64: rawSeed,
    );
  } catch (e, st) {
    onError?.call('Failed signing manifest bytes', e, st);
    stderrSink.writeln('Error: failed signing manifest bytes.');
    return 1;
  }

  final sigFile = File('$manifestPath.sig');
  try {
    await sigFile.writeAsString('$signatureBase64\n', flush: true);
  } catch (e, st) {
    onError?.call('Failed writing signature file', e, st);
    stderrSink.writeln('Error: failed writing signature file: ${sigFile.path}');
    return 1;
  }

  stdoutSink.writeln('Wrote signature: ${sigFile.path}');
  return 0;
}

/// Verifies `<manifest.json>` against `<manifest.json.sig>` using an explicit
/// `[publicKeyBase64]` or [defaultPublicKeyBase64] from `update_public_key.dart`.
Future<int> runVerifyUpdateManifest(
  List<String> args, {
  required StringSink stdoutSink,
  required StringSink stderrSink,
  UpdateVerifier? verifier,
  String defaultPublicKeyBase64 = kUpdatePublicKeyBase64,
  UpdateWarningCallback? onError,
}) async {
  if (args.length < 2 || args.length > 3) {
    stderrSink.writeln(
      'Usage: dart run tool/verify_update_manifest.dart '
      '<manifest.json> <manifest.json.sig> [publicKeyBase64]',
    );
    return 2;
  }

  final manifestFile = File(args[0]);
  final sigFile = File(args[1]);
  final publicKeyBase64 = args.length == 3 ? args[2] : defaultPublicKeyBase64;

  if (!manifestFile.existsSync()) {
    stderrSink.writeln('Error: manifest file not found: ${args[0]}');
    return 1;
  }
  if (!sigFile.existsSync()) {
    stderrSink.writeln('Error: signature file not found: ${args[1]}');
    return 1;
  }

  final Uint8List manifestBytes;
  final String sigText;
  try {
    manifestBytes = await manifestFile.readAsBytes();
    sigText = await sigFile.readAsString();
  } catch (e, st) {
    onError?.call('Failed reading manifest or signature file', e, st);
    stderrSink.writeln('Error: failed reading manifest or signature file.');
    return 1;
  }

  final effectiveVerifier = verifier ?? UpdateVerifier();
  final result = await effectiveVerifier.verifyRawBytes(
    manifestBytes: manifestBytes,
    signatureBase64: sigText,
    publicKeyBase64: publicKeyBase64,
    onError: onError,
  );

  if (!result.isValid) {
    stderrSink.writeln('VERIFY FAILED: ${result.reason ?? 'invalid signature'}');
    return 1;
  }

  stdoutSink.writeln('VERIFY OK: Ed25519 signature matches ${args[0]}');
  return 0;
}
